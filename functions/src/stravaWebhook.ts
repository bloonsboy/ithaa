import { onRequest } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as admin from "firebase-admin";
import axios from "axios";

// ─── Secrets ───
const STRAVA_CLIENT_ID = defineSecret("STRAVA_CLIENT_ID");
const STRAVA_CLIENT_SECRET = defineSecret("STRAVA_CLIENT_SECRET");
const STRAVA_VERIFY_TOKEN = defineSecret("STRAVA_VERIFY_TOKEN");

// ─── Lazy Firestore ───
function getDb(): FirebaseFirestore.Firestore {
    return admin.firestore();
}

// ─── XP Constants ───
const XP_SPORT_QUEST_COMPLETED = 50;

// ═══════════════════════════════════════════════════════════
// stravaWebhook — Handshake GET + Activity POST
// ═══════════════════════════════════════════════════════════
export const stravaWebhook = onRequest(
    {
        region: "europe-west1",
        secrets: [STRAVA_CLIENT_ID, STRAVA_CLIENT_SECRET, STRAVA_VERIFY_TOKEN],
    },
    async (req, res) => {
        // ─────────────────────────────────────────────
        // GET: Strava Webhook Subscription Handshake
        // ─────────────────────────────────────────────
        if (req.method === "GET") {
            const mode = req.query["hub.mode"] as string;
            const token = req.query["hub.verify_token"] as string;
            const challenge = req.query["hub.challenge"] as string;

            if (mode === "subscribe" && token === STRAVA_VERIFY_TOKEN.value()) {
                console.log("🤝 Strava: Webhook handshake validé.");
                res.status(200).json({ "hub.challenge": challenge });
            } else {
                console.warn("⚠️ Strava: Handshake rejeté (token invalide).");
                res.status(403).send("Forbidden");
            }
            return;
        }

        // ─────────────────────────────────────────────
        // POST: Strava Activity Event
        // ─────────────────────────────────────────────
        if (req.method === "POST") {
            try {
                const event = req.body;
                console.log("🏃 Strava webhook event:", JSON.stringify(event));

                // On ne traite que les nouvelles activités
                if (
                    event.object_type !== "activity" ||
                    event.aspect_type !== "create"
                ) {
                    res.status(200).send("EVENT_IGNORED");
                    return;
                }

                const athleteId: number = event.owner_id;
                const activityId: number = event.object_id;

                // 1. Trouver l'utilisateur Firestore via athlete_id
                const userDoc = await findUserByAthleteId(athleteId);
                if (!userDoc) {
                    console.warn(
                        `⚠️ Strava: Aucun utilisateur pour athlete_id ${athleteId}`
                    );
                    res.status(200).send("USER_NOT_FOUND");
                    return;
                }

                const userId = userDoc.id;
                const stravaData = (
                    await getDb()
                        .doc(`users/${userId}/connected_apps/strava`)
                        .get()
                ).data();

                if (!stravaData) {
                    console.warn(`⚠️ Strava: Pas de tokens pour user ${userId}`);
                    res.status(200).send("NO_TOKENS");
                    return;
                }

                // 2. Rafraîchir le token si expiré
                let accessToken = stravaData.access_token as string;
                const expiresAt = stravaData.expires_at as number;

                if (Date.now() / 1000 >= expiresAt) {
                    accessToken = await refreshStravaToken(
                        userId,
                        stravaData.refresh_token as string
                    );
                }

                // 3. Récupérer les détails de l'activité
                const activity = await fetchActivityDetails(
                    activityId,
                    accessToken
                );

                if (!activity) {
                    res.status(200).send("ACTIVITY_FETCH_FAILED");
                    return;
                }

                console.log(
                    `🏃 Activité: ${activity.name} | Type: ${activity.type} | Durée: ${activity.elapsed_time}s`
                );

                // 4. Réconciliation: chercher une quête Sport/Vitalité
                const matched = await reconcileWithQuests(
                    userId,
                    activity
                );

                if (matched) {
                    console.log(
                        `✅ Strava: Quête auto-validée pour ${userId} — +${XP_SPORT_QUEST_COMPLETED} XP`
                    );
                } else {
                    console.log(
                        `ℹ️ Strava: Aucune quête correspondante pour ${userId}`
                    );
                }

                res.status(200).send("EVENT_PROCESSED");
            } catch (error: unknown) {
                const msg =
                    error instanceof Error ? error.message : String(error);
                console.error("❌ Strava webhook error:", msg);
                // Toujours retourner 200 pour que Strava ne réessaie pas indéfiniment
                res.status(200).send("ERROR_HANDLED");
            }
            return;
        }

        res.status(405).send("Method Not Allowed");
    }
);

// ═══════════════════════════════════════════════════════════
// HELPERS
// ═══════════════════════════════════════════════════════════

/** Find Firestore user by Strava athlete_id */
async function findUserByAthleteId(
    athleteId: number
): Promise<FirebaseFirestore.DocumentSnapshot | null> {
    const db = getDb();

    // Requête dans la sous-collection connected_apps/strava
    const usersSnap = await db.collection("users").get();

    for (const userDoc of usersSnap.docs) {
        const stravaDoc = await db
            .doc(`users/${userDoc.id}/connected_apps/strava`)
            .get();
        if (stravaDoc.exists && stravaDoc.data()?.athlete_id === athleteId) {
            return userDoc;
        }
    }

    return null;
}

/** Refresh Strava access token using refresh_token */
async function refreshStravaToken(
    userId: string,
    refreshToken: string
): Promise<string> {
    console.log(`🔄 Strava: Rafraîchissement du token pour ${userId}`);

    const response = await axios.post("https://www.strava.com/oauth/token", {
        client_id: STRAVA_CLIENT_ID.value(),
        client_secret: STRAVA_CLIENT_SECRET.value(),
        grant_type: "refresh_token",
        refresh_token: refreshToken,
    });

    const { access_token, refresh_token, expires_at } = response.data;

    // Mettre à jour les tokens dans Firestore
    await getDb()
        .doc(`users/${userId}/connected_apps/strava`)
        .update({
            access_token,
            refresh_token,
            expires_at,
        });

    return access_token;
}

/** Fetch activity details from Strava API */
async function fetchActivityDetails(
    activityId: number,
    accessToken: string
): Promise<StravaActivity | null> {
    try {
        const response = await axios.get(
            `https://www.strava.com/api/v3/activities/${activityId}`,
            {
                headers: { Authorization: `Bearer ${accessToken}` },
                timeout: 8000,
            }
        );
        return response.data as StravaActivity;
    } catch (error: unknown) {
        const msg = error instanceof Error ? error.message : String(error);
        console.error(`❌ Strava: Erreur fetch activité ${activityId}: ${msg}`);
        return null;
    }
}

/** Reconcile Strava activity with user's scheduled quests */
async function reconcileWithQuests(
    userId: string,
    activity: StravaActivity
): Promise<boolean> {
    const db = getDb();

    // Déterminer la fenêtre temporelle de l'activité
    const activityStart = new Date(activity.start_date_local);
    const activityEnd = new Date(
        activityStart.getTime() + activity.elapsed_time * 1000
    );

    // Fenêtre de recherche: 1h avant → 1h après l'activité (tolérance)
    const searchStart = new Date(activityStart.getTime() - 60 * 60 * 1000);
    const searchEnd = new Date(activityEnd.getTime() + 60 * 60 * 1000);

    // Chercher dans discovery_feed et/ou des quêtes planifiées
    // On cherche les quêtes sport/vitalité dans la plage horaire
    const questsSnap = await db
        .collection(`users/${userId}/quests`)
        .where("pillar", "in", ["vitalite", "sport"])
        .where("completed", "==", false)
        .where("scheduled_start", ">=", admin.firestore.Timestamp.fromDate(searchStart))
        .where("scheduled_start", "<=", admin.firestore.Timestamp.fromDate(searchEnd))
        .get();

    if (questsSnap.empty) {
        return false;
    }

    // Prendre la première quête qui matche
    const questDoc = questsSnap.docs[0];
    const batch = db.batch();

    // Marquer la quête comme complétée
    batch.update(questDoc.ref, {
        completed: true,
        completed_at: admin.firestore.FieldValue.serverTimestamp(),
        validation_source: "strava",
        strava_activity_id: activity.id,
        strava_activity_type: activity.type,
        strava_duration_seconds: activity.elapsed_time,
    });

    // Ajouter l'XP au profil
    const userRef = db.doc(`users/${userId}`);
    batch.update(userRef, {
        xp_total: admin.firestore.FieldValue.increment(XP_SPORT_QUEST_COMPLETED),
        quests_completed: admin.firestore.FieldValue.increment(1),
    });

    await batch.commit();
    return true;
}

// ─── Types ───
interface StravaActivity {
    id: number;
    name: string;
    type: string; // "Run", "Ride", "Swim", "Workout", etc.
    sport_type: string;
    start_date: string; // ISO UTC
    start_date_local: string; // ISO local
    elapsed_time: number; // seconds
    moving_time: number; // seconds
    distance: number; // meters
    average_speed: number;
    max_speed: number;
    average_heartrate?: number;
    max_heartrate?: number;
    calories?: number;
}
