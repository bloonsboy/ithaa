import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { setGlobalOptions } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { VertexAI } from "@google-cloud/vertexai";

// Initialisation Firebase Admin — DOIT être avant tout import qui utilise Firestore
admin.initializeApp();

// Re-export scheduled functions (après initializeApp)
export { generateDailyDiscovery } from "./generateDailyDiscovery.js";
export { stravaAuthorize, stravaCallback } from "./stravaAuth.js";
export { stravaWebhook } from "./stravaWebhook.js";

// 1. CONFIGURATION RÉGIONALE
setGlobalOptions({ region: "europe-west1" });

const db = admin.firestore();

// 2. CONFIGURATION VERTEX AI (Le Cerveau)
// On pointe vers us-central1 car c'est le hub principal pour Gemini 2.5 Pro (GA)
const project = process.env.GCLOUD_PROJECT || "itha-app";
const vertexAI = new VertexAI({ project: project, location: "us-central1" });

// Le modèle stable défini dans tes screenshots
const model = vertexAI.getGenerativeModel({ model: "gemini-2.5-pro" });

export const timeArchitect = onDocumentCreated(
    "users/{userId}/pending_actions/{actionId}",
    async (event) => {
        // Vérifications de sécurité standard
        if (!event.data) return;

        const snap = event.data;
        const actionData = snap.data();

        // On ne traite que les demandes en attente ("PENDING")
        if (!actionData || (actionData as any).status !== "PENDING") return;

        try {
            console.log("Time Architect: Démarrage de la génération...");

            // Passage en statut PROCESSING pour éviter les boucles infinies
            await snap.ref.update({ status: "PROCESSING" });

            // --- A. RÉCUPERATION DU CONTEXTE (Cerveau) ---
            const configDoc = await db.doc("system_config/time_architect").get();
            const systemPrompt = configDoc.data()?.system_prompt || "Tu es l'Architecte Temporel.";

            // --- B. CALCUL TEMPOREL DYNAMIQUE (Anti-Hallucination) ---
            // 1. On récupère la timezone de l'user (envoyée par l'app mobile)
            const userTimezone = (actionData as any).payload?.timezone || "UTC";

            // 2. On calcule la date "MAINTENANT" pour cet utilisateur précis
            const now = new Date();

            // Format lisible par l'IA : "Dimanche 8 février 2026"
            const currentDateString = now.toLocaleDateString("fr-FR", {
                weekday: 'long',
                year: 'numeric',
                month: 'long',
                day: 'numeric',
                timeZone: userTimezone
            });

            // L'année explicite (2026, 2027...)
            const currentYear = now.getFullYear();

            // --- C. PRÉPARATION DES DONNÉES ---
            const blueprint = (actionData as any).payload?.blueprint || "Aucune demande";
            const mapping = (actionData as any).payload?.calendar_mapping || "Aucun mapping";

            // Données calendrier RÉELLES injectées par l'app mobile
            const realCalendars = (actionData as any).payload?.calendars || [];
            const busySlots = (actionData as any).payload?.busy_slots || [];

            // Sécurité: Si pas de calendriers réels, on ne peut pas continuer
            if (realCalendars.length === 0) {
                console.log("⚠️ Aucune donnée calendrier réelle reçue.");
                await snap.ref.update({
                    status: "ERROR",
                    error: "NO_CALENDAR_DATA",
                    message: "Je n'arrive pas à accéder à tes agendas. Peux-tu vérifier que tu m'as bien donné les accès lors de ta connexion ?"
                });
                return;
            }

            // --- D. CONSTRUCTION DU PROMPT ---
            const promptUser = `
        CONTEXTE TEMPOREL STRICT (RÉALITÉ):
        - NOUS SOMMES LE : ${currentDateString}
        - ANNÉE ACTUELLE : ${currentYear}
        - TIMEZONE UTILISATEUR : ${userTimezone}
        
        RÈGLES TEMPORELLES:
        1. Toutes les dates générées (start/end) DOIVENT être dans le futur par rapport à "MAINTENANT".
        2. Interdiction d'inventer des dates en 2024 ou 2025 (sauf si nous sommes réellement en 2025).
        3. Les heures doivent respecter la Timezone : ${userTimezone}.

        CALENDRIERS RÉELS DE L'UTILISATEUR (OBLIGATOIRE D'UTILISER):
        ${JSON.stringify(realCalendars, null, 2)}

        CRÉNEAUX DÉJÀ OCCUPÉS (NE PAS CHEVAUCHER):
        ${JSON.stringify(busySlots, null, 2)}

        DONNÉES UTILISATEUR:
        - Demande (Blueprint): ${JSON.stringify(blueprint)}
        - Mapping Calendrier: ${JSON.stringify(mapping)}
        
        MISSION:
        Génère un JSON avec le format EXACT suivant:
        {
          "actions": [
            {
              "title": "Nom de l'événement",
              "start": "2026-02-10T07:00:00",
              "end": "2026-02-10T08:00:00",
              "description": "Description optionnelle",
              "pillar": "vitalite"
            }
          ],
          "introspection_time": "19:00"
        }

        RÈGLES PILIERS (OBLIGATOIRE):
        - Chaque action DOIT avoir un champ "pillar" parmi: "accomplissement", "vitalite", "exploration", "introspection"
        - accomplissement = travail, projets, objectifs professionnels
        - vitalite = sport, santé, bien-être physique
        - exploration = culture, loisirs, découvertes personnelles
        - introspection = réflexion, méditation, bilans

        RÈGLES CALENDRIERS RÉELS:
        - Utilise UNIQUEMENT les noms de calendriers fournis dans "CALENDRIERS RÉELS"
        - N'INVENTE JAMAIS de noms de calendriers (pas de "Natation", "Sport", "Gym", etc. sauf si EXPLICITEMENT présent dans la liste ci-dessus)
        - Ne propose JAMAIS de créneaux qui chevauchent les "CRÉNEAUX DÉJÀ OCCUPÉS"
        
        RÈGLE ANTI-HALLUCINATION (CRITIQUE):
        - Si la liste "CALENDRIERS RÉELS" est vide ou contient uniquement le calendrier principal, dis-le EXPLICITEMENT
        - Dans ce cas, propose à l'utilisateur de créer ses premiers événements ou de vérifier sa connexion Google
        - NE SIMULE JAMAIS des calendriers ou événements inexistants
        - Si tu ne vois pas d'événements existants, dis "Je ne vois aucun événement dans ton calendrier" au lieu d'en inventer

        BILAN HEBDOMADAIRE:
        - Si l'utilisateur a choisi une heure pour son bilan dominical, inclus "introspection_time" avec l'heure au format "HH:mm"
        - Cette heure servira à créer automatiquement un événement "Bilan Hebdomadaire" de 15 minutes chaque dimanche
      `;

            // --- E. APPEL À L'IA (GEMINI) ---
            const result = await model.generateContent({
                contents: [{ role: "user", parts: [{ text: systemPrompt + "\n" + promptUser }] }],
            });

            // Nettoyage de la réponse (retrait des balises Markdown ```json)
            const responseText = result.response.candidates?.[0]?.content?.parts?.[0]?.text;
            const cleanJson = responseText?.replace(/```json/g, "").replace(/```/g, "") || "{}";

            let plan;
            try {
                plan = JSON.parse(cleanJson);
            } catch (e) {
                console.error("Erreur JSON:", e);
                plan = { error: "Invalid JSON", raw: responseText };
            }

            // --- F. SAUVEGARDE DU RÉSULTAT ---
            await snap.ref.update({
                status: "COMPLETED",
                result: plan, // Le plan JSON prêt pour le "Maçon" (Google Calendar)
                model_used: "gemini-2.5-pro",
                completedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            console.log("Time Architect: Mission accomplie.");

        } catch (error: any) {
            console.error("Erreur Time Architect:", error);
            await snap.ref.update({ status: "ERROR", error: error.message || JSON.stringify(error) });
        }
    }
);