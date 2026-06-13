import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineSecret } from "firebase-functions/params";
import * as admin from "firebase-admin";
import { GoogleGenAI } from "@google/genai";
import axios from "axios";
import { DateTime } from "luxon";

// ─── Secrets (injected at runtime by Cloud Functions) ───
const NEWS_API_KEY = defineSecret("NEWS_API_KEY");
const OPENAGENDA_KEY = defineSecret("OPENAGENDA_KEY");
const YOUTUBE_API_KEY = defineSecret("YOUTUBE_API_KEY");
const LISTEN_NOTES_API_KEY = defineSecret("LISTEN_NOTES_API_KEY");

// ─── Firestore reference (lazy — avoid calling before initializeApp) ───
function getDb(): FirebaseFirestore.Firestore {
    return admin.firestore();
}

// ─── Types ───
interface RawItem {
    title: string;
    url: string;
    source: string;
    media_type: "article" | "event" | "video" | "podcast";
    thumbnail?: string;
    description?: string;
}

interface UserDiscoveryProfile {
    uid: string;
    timezone: string;
    city?: string;
    discovery_radar: number;
    keywords: string[];
    keywordMediaMap: { keyword: string; media_type: string }[];
}

type MediaType = "article" | "event" | "video" | "podcast";

// ═══════════════════════════════════════════════════════════
// EXPORT: Scheduled Cloud Function — every hour
// ═══════════════════════════════════════════════════════════
export const generateDailyDiscovery = onSchedule(
    {
        schedule: "0 * * * *",
        region: "europe-west1",
        timeoutSeconds: 300,
        memory: "512MiB",
        secrets: [NEWS_API_KEY, OPENAGENDA_KEY, YOUTUBE_API_KEY, LISTEN_NOTES_API_KEY],
    },
    async () => {
        console.log("🔭 Discovery: Début du cycle horaire...");

        try {
            // 1. Query users with discovery profile
            const usersSnapshot = await getDb()
                .collection("users")
                .where("discovery_seeds", "!=", null)
                .get();

            if (usersSnapshot.empty) {
                console.log("🔭 Discovery: Aucun utilisateur avec discovery_seeds.");
                return;
            }

            let processedCount = 0;

            for (const userDoc of usersSnapshot.docs) {
                try {
                    const userData = userDoc.data();
                    const uid = userDoc.id;

                    // ── Guard: required fields ──
                    const timezone = userData.location_context?.timezone;
                    const discoverySeeds = userData.discovery_seeds;

                    if (!timezone || !discoverySeeds) {
                        continue;
                    }

                    // ── Guard: timezone filter (06:00–06:59 local) ──
                    const localNow = DateTime.now().setZone(timezone);
                    if (!localNow.isValid) {
                        console.warn(`⚠️ Timezone invalide pour ${uid}: "${timezone}"`);
                        continue;
                    }

                    if (localNow.hour !== 6) {
                        continue; // Not 6AM for this user, skip
                    }

                    console.log(`🔭 Discovery: 6h du matin pour ${uid} (${timezone})`);

                    // ── Build user profile ──
                    const profile = buildUserProfile(uid, userData, timezone);

                    // ── Fetch raw items from APIs ──
                    const rawItems = await fetchAllSources(profile);
                    console.log(`🔭 ${uid}: ${rawItems.length} items bruts collectés.`);

                    if (rawItems.length === 0) {
                        console.log(`🔭 ${uid}: Aucun item, skip curation.`);
                        continue;
                    }

                    // ── Load curator prompt ──
                    const curatorDoc = await getDb()
                        .doc("system_config/discovery_curator_prompt")
                        .get();
                    const curatorPrompt =
                        curatorDoc.data()?.system_prompt ||
                        "Tu es un curateur de contenu. Sélectionne les items les plus pertinents.";

                    // ── Gemini curation ──
                    const curatedItems = await curateWithGemini(
                        profile,
                        rawItems,
                        curatorPrompt
                    );

                    // ── Save to Firestore ──
                    await saveDiscoveryFeed(uid, curatedItems);

                    // ── Duolingo streak check (non-blocking) ──
                    try {
                        await checkDuolingoStreak(uid);
                    } catch (duoErr: unknown) {
                        const duoMsg = duoErr instanceof Error ? duoErr.message : String(duoErr);
                        console.warn(`⚠️ Duolingo check failed for ${uid}: ${duoMsg}`);
                    }

                    processedCount++;
                    console.log(
                        `✅ ${uid}: ${curatedItems.length} items curés et sauvegardés.`
                    );
                } catch (userError: unknown) {
                    const msg =
                        userError instanceof Error ? userError.message : String(userError);
                    console.error(
                        `❌ Discovery error for user ${userDoc.id}: ${msg}`
                    );
                    // Continue to next user
                }
            }

            console.log(
                `🔭 Discovery: Cycle terminé. ${processedCount} utilisateurs traités.`
            );
        } catch (error: unknown) {
            const msg = error instanceof Error ? error.message : String(error);
            console.error("❌ Discovery fatal error:", msg);
        }
    }
);

// ═══════════════════════════════════════════════════════════
// HELPERS
// ═══════════════════════════════════════════════════════════

/** Build a structured profile from Firestore user data */
function buildUserProfile(
    uid: string,
    userData: FirebaseFirestore.DocumentData,
    timezone: string
): UserDiscoveryProfile {
    const seeds = userData.discovery_seeds || {};

    // Collect all keyword pools
    const allKeywords: string[] = [
        ...(seeds.accomplishment_topics || []),
        ...(seeds.vitality_preferences || []),
        ...(seeds.exploration_interests || []),
    ];

    // Pick 2–3 random keywords
    const count = Math.min(allKeywords.length, Math.random() < 0.5 ? 2 : 3);
    const shuffled = allKeywords.sort(() => Math.random() - 0.5);
    const selected = shuffled.slice(0, count);

    // Assign random media type per keyword
    const mediaTypes: MediaType[] = ["article", "event", "video", "podcast"];
    const keywordMediaMap = selected.map((kw) => ({
        keyword: kw,
        media_type: mediaTypes[Math.floor(Math.random() * mediaTypes.length)],
    }));

    return {
        uid,
        timezone,
        city: userData.location_context?.city,
        discovery_radar: userData.discovery_radar || 2,
        keywords: selected,
        keywordMediaMap,
    };
}

/** Fetch content from all assigned sources for a user */
async function fetchAllSources(
    profile: UserDiscoveryProfile
): Promise<RawItem[]> {
    const allItems: RawItem[] = [];

    for (const { keyword, media_type } of profile.keywordMediaMap) {
        try {
            let items: RawItem[] = [];

            switch (media_type) {
                case "article":
                    items = await fetchArticles(keyword);
                    break;
                case "event":
                    items = await fetchEvents(keyword, profile.city);
                    break;
                case "video":
                    items = await fetchVideos(keyword);
                    break;
                case "podcast":
                    items = await fetchPodcasts(keyword);
                    break;
            }

            allItems.push(...items);
        } catch (sourceError: unknown) {
            const msg =
                sourceError instanceof Error ? sourceError.message : String(sourceError);
            console.warn(
                `⚠️ Source ${media_type} failed for "${keyword}": ${msg}`
            );
        }
    }

    return allItems;
}

// ─── API: NewsAPI ───
async function fetchArticles(query: string): Promise<RawItem[]> {
    const apiKey = NEWS_API_KEY.value();
    const url = `https://newsapi.org/v2/everything?q=${encodeURIComponent(query)}&pageSize=10&sortBy=relevancy&language=fr&apiKey=${apiKey}`;

    const response = await axios.get(url, { timeout: 8000 });
    const articles = response.data?.articles || [];

    return articles.slice(0, 10).map((a: Record<string, unknown>) => ({
        title: a.title || "Sans titre",
        url: a.url || "",
        source: (a.source as Record<string, unknown>)?.name || "NewsAPI",
        media_type: "article" as const,
        thumbnail: a.urlToImage || undefined,
        description: a.description || undefined,
    }));
}

// ─── API: OpenAgenda ───
async function fetchEvents(
    query: string,
    city?: string
): Promise<RawItem[]> {
    const apiKey = OPENAGENDA_KEY.value();
    let url = `https://api.openagenda.com/v2/events?key=${apiKey}&search=${encodeURIComponent(query)}&size=10&lang=fr`;

    if (city) {
        url += `&city=${encodeURIComponent(city)}`;
    }

    const response = await axios.get(url, { timeout: 8000 });
    const events = response.data?.events || [];

    return events.slice(0, 10).map((e: Record<string, unknown>) => ({
        title:
            (e.title as Record<string, string>)?.fr ||
            (e.title as string) ||
            "Événement",
        url: e.canonicalUrl || e.url || "",
        source: "OpenAgenda",
        media_type: "event" as const,
        thumbnail:
            (e.image as Record<string, unknown>)?.base
                ? `${(e.image as Record<string, unknown>).base}${(e.image as Record<string, unknown>).filename}`
                : undefined,
        description:
            (e.description as Record<string, string>)?.fr ||
            (e.description as string) ||
            undefined,
    }));
}

// ─── API: YouTube Data API v3 ───
async function fetchVideos(query: string): Promise<RawItem[]> {
    const apiKey = YOUTUBE_API_KEY.value();
    const url = `https://www.googleapis.com/youtube/v3/search?part=snippet&type=video&maxResults=10&q=${encodeURIComponent(query)}&relevanceLanguage=fr&key=${apiKey}`;

    const response = await axios.get(url, { timeout: 8000 });
    const items = response.data?.items || [];

    return items.slice(0, 10).map((v: Record<string, unknown>) => {
        const snippet = v.snippet as Record<string, unknown>;
        const videoId = (v.id as Record<string, unknown>)?.videoId;
        return {
            title: (snippet?.title as string) || "Vidéo",
            url: `https://www.youtube.com/watch?v=${videoId}`,
            source: "YouTube",
            media_type: "video" as const,
            thumbnail:
                ((snippet?.thumbnails as Record<string, unknown>)
                    ?.medium as Record<string, unknown>)?.url || undefined,
            description: (snippet?.description as string) || undefined,
        };
    });
}


// Endpoint réel: https://listen-api.listennotes.com/api/v2/search?q={query}&type=episode&language=French
// Header: X-ListenAPI-Key: {LISTEN_NOTES_KEY}
// ─── API: Listen Notes ───

async function fetchPodcasts(query: string): Promise<RawItem[]> {
    const apiKey = LISTEN_NOTES_API_KEY.value();
    const url = `https://listen-api.listennotes.com/api/v2/search?q=${encodeURIComponent(query)}&type=episode&language=French`;

    const response = await axios.get(url, {
        headers: {
            'X-ListenAPI-Key': apiKey
        },
        timeout: 8000
    });

    const results = response.data?.results || [];

    return results.slice(0, 10).map((p: Record<string, unknown>) => ({
        title: (p.title_original as string) || "Podcast",
        url: (p.listennotes_url as string) || (p.audio as string) || "",
        source: ((p.podcast as Record<string, unknown>)?.title_original as string) || "Listen Notes",
        media_type: "podcast" as const,
        thumbnail: (p.thumbnail as string) || undefined,
        description: (p.description_original as string) || undefined,
    }));
}

// ═══════════════════════════════════════════════════════════
// GEMINI CURATION
// ═══════════════════════════════════════════════════════════

/** Call Gemini to curate and rank raw items */
async function curateWithGemini(
    profile: UserDiscoveryProfile,
    rawItems: RawItem[],
    curatorPrompt: string
): Promise<Record<string, unknown>[]> {
    const project = process.env.GCLOUD_PROJECT || "itha-app";

    const genai = new GoogleGenAI({
        vertexai: true,
        project: project,
        location: "us-central1",
    });

    const userPrompt = `
PROFIL UTILISATEUR:
- Mots-clés du jour: ${JSON.stringify(profile.keywords)}
- Ville: ${profile.city || "Non renseignée"}
- Fuseau horaire: ${profile.timezone}

ITEMS BRUTS À CURATE (raw_daily_items):
${JSON.stringify(rawItems, null, 2)}

MISSION:
Tu dois retourner exactement 9 items curés, répartis comme suit :

NIVEAU 1 — PRÉCISION STRICTE (radar_level: 1) : Sélectionne 3 items qui correspondent EXACTEMENT aux mots-clés de l'utilisateur. Aucune digression.
NIVEAU 2 — ÉQUILIBRE (radar_level: 2) : Sélectionne 3 items dont 50% correspondent aux mots-clés et 50% à des sujets connexes/adjacents qui élargissent légèrement les horizons.
NIVEAU 3 — CURIOSITÉ TOTALE (radar_level: 3) : Sélectionne 3 items qui surprennent l'utilisateur avec des thèmes inattendus, rares ou exploratoires qui respectent l'esprit de ses piliers mais sortent de sa zone de confort. Si les raw_daily_items ne contiennent pas assez de contenu surprenant, INVENTE des suggestions pertinentes.

Pour chaque item retenu, retourne un objet JSON avec:
{
  "title": "Titre enrichi",
  "url": "URL originale",
  "media_type": "article|event|video|podcast",
  "pillar": "accomplissement|vitalite|exploration|introspection",
  "source": "Nom de la source",
  "summary": "Résumé engageant en 2 phrases max",
  "relevance_score": 0.0-1.0,
  "thumbnail": "URL image si disponible",
  "radar_level": 1|2|3
}

Retourne un tableau JSON de 9 objets: [{ ... }, { ... }, ...]
Trie par radar_level croissant, puis par relevance_score décroissant.
`;

    const response = await genai.models.generateContent({
        model: "gemini-2.5-flash",
        contents: curatorPrompt + "\n\n" + userPrompt,
        config: {
            responseMimeType: "application/json",
        },
    });

    const text = response.text || "[]";

    try {
        const parsed = JSON.parse(text);
        // Handle both array and object-with-array responses
        if (Array.isArray(parsed)) return parsed;
        if (parsed.items && Array.isArray(parsed.items)) return parsed.items;
        if (parsed.results && Array.isArray(parsed.results)) return parsed.results;
        console.warn("⚠️ Gemini response format unexpected, wrapping in array");
        return [parsed];
    } catch (parseError) {
        console.error("❌ Gemini JSON parse error:", parseError);
        return [];
    }
}

// ═══════════════════════════════════════════════════════════
// FIRESTORE WRITE
// ═══════════════════════════════════════════════════════════

/** Save curated items to user's discovery_feed subcollection */
async function saveDiscoveryFeed(
    uid: string,
    items: Record<string, unknown>[]
): Promise<void> {
    const feedRef = getDb()
        .collection("users")
        .doc(uid)
        .collection("discovery_feed");

    const batch = getDb().batch();
    const now = admin.firestore.FieldValue.serverTimestamp();
    const dateKey = DateTime.now().toISODate(); // "2026-02-22"

    for (const item of items) {
        const docRef = feedRef.doc(); // Auto-generated ID
        batch.set(docRef, {
            ...item,
            date_key: dateKey,
            createdAt: now,
            read: false,
            bookmarked: false,
        });
    }

    await batch.commit();
}

// ═══════════════════════════════════════════════════════════
// DUOLINGO STREAK POLLING
// ═══════════════════════════════════════════════════════════

const XP_DUOLINGO_STREAK = 25;

/** Check Duolingo streak for a user and auto-validate language quests */
async function checkDuolingoStreak(userId: string): Promise<void> {
    const db = getDb();

    // 1. Vérifier si l'utilisateur a un compte Duolingo lié
    const duoDoc = await db
        .doc(`users/${userId}/connected_apps/duolingo`)
        .get();

    if (!duoDoc.exists) return;

    const duoData = duoDoc.data();
    const username = duoData?.duolingo_username as string | undefined;
    if (!username) return;

    const lastStreak = (duoData?.last_streak as number) || 0;

    // 2. Interroger l'API publique Duolingo
    let currentStreak = 0;
    try {
        const response = await axios.get(
            `https://www.duolingo.com/2017-06-30/users?username=${encodeURIComponent(username)}`,
            { timeout: 8000 }
        );

        const users = response.data?.users;
        if (!users || users.length === 0) {
            console.warn(`⚠️ Duolingo: Utilisateur "${username}" non trouvé.`);
            return;
        }

        currentStreak = users[0].streak || 0;
    } catch (apiErr: unknown) {
        const msg = apiErr instanceof Error ? apiErr.message : String(apiErr);
        console.warn(`⚠️ Duolingo API inaccessible: ${msg}`);
        return; // Don't block, just skip
    }

    console.log(
        `🦉 Duolingo ${userId}: streak ${lastStreak} → ${currentStreak}`
    );

    // 3. Si la streak a augmenté → auto-validation
    if (currentStreak > lastStreak) {
        // Chercher une quête Langues/Apprentissage du jour
        const today = new Date();
        today.setHours(0, 0, 0, 0);
        const tomorrow = new Date(today);
        tomorrow.setDate(tomorrow.getDate() + 1);

        const questsSnap = await db
            .collection(`users/${userId}/quests`)
            .where("pillar", "in", ["exploration", "apprentissage"])
            .where("completed", "==", false)
            .where(
                "scheduled_start",
                ">=",
                admin.firestore.Timestamp.fromDate(today)
            )
            .where(
                "scheduled_start",
                "<",
                admin.firestore.Timestamp.fromDate(tomorrow)
            )
            .get();

        const batch = db.batch();

        if (!questsSnap.empty) {
            // Marquer la première quête correspondante comme complétée
            const questDoc = questsSnap.docs[0];
            batch.update(questDoc.ref, {
                completed: true,
                completed_at: admin.firestore.FieldValue.serverTimestamp(),
                validation_source: "duolingo",
                duolingo_streak: currentStreak,
            });

            // Ajouter l'XP au profil
            batch.update(db.doc(`users/${userId}`), {
                xp_total:
                    admin.firestore.FieldValue.increment(XP_DUOLINGO_STREAK),
                quests_completed: admin.firestore.FieldValue.increment(1),
            });

            console.log(
                `✅ Duolingo: Quête validée pour ${userId} — +${XP_DUOLINGO_STREAK} XP`
            );
        }

        // Toujours mettre à jour la streak stockée
        batch.update(duoDoc.ref, {
            last_streak: currentStreak,
            last_checked: admin.firestore.FieldValue.serverTimestamp(),
        });

        await batch.commit();
    } else {
        // Pas d'augmentation, juste mettre à jour la date de vérification
        await duoDoc.ref.update({
            last_checked: admin.firestore.FieldValue.serverTimestamp(),
        });
    }
}
