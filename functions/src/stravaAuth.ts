import { onRequest } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as admin from "firebase-admin";
import axios from "axios";

// ─── Secrets ───
const STRAVA_CLIENT_ID = defineSecret("STRAVA_CLIENT_ID");
const STRAVA_CLIENT_SECRET = defineSecret("STRAVA_CLIENT_SECRET");

// ─── Constants ───
const REDIRECT_URI = "https://itha-app.firebaseapp.com/stravaCallback";
const STRAVA_SCOPES = "read,activity:read_all";

// ─── Lazy Firestore ───
function getDb(): FirebaseFirestore.Firestore {
    return admin.firestore();
}

// ═══════════════════════════════════════════════════════════
// 1. stravaAuthorize — Redirige vers la page d'autorisation Strava
// ═══════════════════════════════════════════════════════════
export const stravaAuthorize = onRequest(
    {
        region: "europe-west1",
        secrets: [STRAVA_CLIENT_ID],
    },
    (req, res) => {
        // Récupérer l'UID Firebase depuis le query param (passé par l'app)
        const userId = req.query.userId as string;

        if (!userId) {
            res.status(400).send("Missing userId parameter.");
            return;
        }

        const clientId = STRAVA_CLIENT_ID.value();

        // Construire l'URL d'autorisation Strava
        // On passe l'userId dans le state pour le récupérer dans le callback
        const authUrl = new URL("https://www.strava.com/oauth/authorize");
        authUrl.searchParams.set("client_id", clientId);
        authUrl.searchParams.set("redirect_uri", REDIRECT_URI);
        authUrl.searchParams.set("response_type", "code");
        authUrl.searchParams.set("scope", STRAVA_SCOPES);
        authUrl.searchParams.set("state", userId); // Permet de retrouver l'user au callback
        authUrl.searchParams.set("approval_prompt", "auto");

        console.log(`🏃 Strava: Redirection OAuth pour user ${userId}`);
        res.redirect(authUrl.toString());
    }
);

// ═══════════════════════════════════════════════════════════
// 2. stravaCallback — Échange le code contre les tokens
// ═══════════════════════════════════════════════════════════
export const stravaCallback = onRequest(
    {
        region: "europe-west1",
        secrets: [STRAVA_CLIENT_ID, STRAVA_CLIENT_SECRET],
    },
    async (req, res) => {
        try {
            // ── Vérifier si l'utilisateur a annulé ──
            const error = req.query.error as string | undefined;
            if (error) {
                console.warn(`⚠️ Strava: Autorisation refusée — ${error}`);
                res.status(400).send(`
                    <html><body style="font-family:sans-serif;text-align:center;padding:60px;">
                        <h2>❌ Connexion Strava annulée</h2>
                        <p>Tu as refusé l'autorisation. Tu peux réessayer depuis l'application Itha.</p>
                    </body></html>
                `);
                return;
            }

            // ── Récupérer le code et le state (userId) ──
            const code = req.query.code as string;
            const userId = req.query.state as string;

            if (!code || !userId) {
                res.status(400).send("Missing code or state parameter.");
                return;
            }

            console.log(`🏃 Strava: Échange de code pour user ${userId}`);

            // ── Échanger le code contre les tokens ──
            const tokenResponse = await axios.post(
                "https://www.strava.com/oauth/token",
                {
                    client_id: STRAVA_CLIENT_ID.value(),
                    client_secret: STRAVA_CLIENT_SECRET.value(),
                    code: code,
                    grant_type: "authorization_code",
                }
            );

            const {
                access_token,
                refresh_token,
                expires_at,
                athlete,
            } = tokenResponse.data;

            // ── Sauvegarder dans Firestore ──
            await getDb()
                .collection("users")
                .doc(userId)
                .collection("connected_apps")
                .doc("strava")
                .set(
                    {
                        access_token,
                        refresh_token,
                        expires_at,
                        athlete_id: athlete?.id,
                        athlete_name: `${athlete?.firstname || ""} ${athlete?.lastname || ""}`.trim(),
                        connected_at: admin.firestore.FieldValue.serverTimestamp(),
                        status: "connected",
                    },
                    { merge: true }
                );

            console.log(`✅ Strava: Tokens sauvegardés pour ${userId} (athlete: ${athlete?.id})`);

            // ── Page de succès ──
            res.status(200).send(`
                <html>
                <head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
                <body style="font-family:sans-serif;text-align:center;padding:60px;background:#0F0F1A;color:white;">
                    <h2>✅ Strava connecté avec succès !</h2>
                    <p>Bienvenue ${athlete?.firstname || ""} 🏃</p>
                    <p style="color:#888;">Tu peux fermer cette page et retourner sur Itha.</p>
                </body>
                </html>
            `);
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : String(err);
            console.error("❌ Strava callback error:", msg);
            res.status(500).send(`
                <html><body style="font-family:sans-serif;text-align:center;padding:60px;">
                    <h2>❌ Erreur de connexion Strava</h2>
                    <p>Une erreur s'est produite lors de la connexion.</p>
                    <p style="color:#888;">${msg}</p>
                </body></html>
            `);
        }
    }
);
