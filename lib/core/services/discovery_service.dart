import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/models.dart';

/// Streams personalised recommendations from the user's Firestore
/// `discovery_feed` subcollection, which is populated each morning by the
/// `generateDailyDiscovery` Cloud Function.
///
/// Why a Stream and not a Future: real-time updates arrive without a pull,
/// and the widget tree reflects new documents the moment the CF writes them.
class DiscoveryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Listens to `users/{userId}/discovery_feed` ordered by [createdAt] desc
  /// and maps each document to a [Recommendation] via [Recommendation.fromFirestore].
  Stream<List<Recommendation>> getDiscoveryFeed(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('discovery_feed')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Recommendation.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  /// Creates a mock discovery document dated today so it appears immediately
  /// on the Discover screen. Intended for development only.
  Future<void> generateMockDiscoveryForToday() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final mockItems = [
      // --- NIVEAU 1 : Zone de confort ---
      {
        'title': "L'évolution mythique de la Fender Stratocaster",
        'summary': "Découvrez comment cette guitare a façonné l'histoire de la musique moderne.",
        'media_type': 'article',
        'pillar': 'exploration',
        'url': 'https://www.fender.com/articles/behind-the-scenes/the-history-of-the-fender-stratocaster-the-1950s',
        'thumbnail': 'https://images.unsplash.com/photo-1510915361894-db8b60106cb1?w=800&q=80',
        'radar_level': 1,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "Les secrets des nez de Grasse",
        'summary': "Plongée sonore dans la capitale mondiale de la parfumerie.",
        'media_type': 'podcast',
        'pillar': 'exploration',
        'url': 'https://mag.bynez.com/podcastsbynez-parfum/smell-talks-se-former-a-grasse/',
        'thumbnail': 'https://images.unsplash.com/photo-1594035910387-fea47794261f?w=800&q=80',
        'radar_level': 1,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "La vraie pâte à pizza Napolitaine",
        'summary': "Le guide ultime étape par étape pour réussir sa pâte à la maison.",
        'media_type': 'video',
        'pillar': 'exploration',
        'url': 'https://www.youtube.com/watch?v=1-SJGQ2HLp8',
        'thumbnail': 'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800&q=80',
        'radar_level': 1,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },

      // --- NIVEAU 2 : Connexes / Tangentes ---
      {
        'title': "Créer des mondes sonores pour le cinéma",
        'summary': "Du musicien au sound designer : l'art de manipuler le son.",
        'media_type': 'podcast',
        'pillar': 'exploration',
        'url': 'https://www.arteradio.com/',
        'thumbnail': 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&q=80',
        'radar_level': 2,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "Initiation à la dégustation : Le vocabulaire du vin",
        'summary': "Entraînez votre palais et votre odorat à reconnaître les subtilités des grands crus.",
        'media_type': 'article',
        'pillar': 'exploration',
        'url': 'https://www.ecole-vins-spiritueux.com/fr/magazine-vin/2021-01-25,gouter-le-vin',
        'thumbnail': 'https://images.unsplash.com/photo-1506377247377-2a5b3b417ebb?w=800&q=80',
        'radar_level': 2,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "La magie de la fermentation et du levain",
        'summary': "Comprendre la biologie derrière la boulangerie.",
        'media_type': 'video',
        'pillar': 'exploration',
        'url': 'https://www.youtube.com/watch?v=2FVfJTGpXnU',
        'thumbnail': 'https://images.unsplash.com/photo-1585478259715-876acc5be8eb?w=800&q=80',
        'radar_level': 2,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },

      // --- NIVEAU 3 : Hors de la zone de confort ---
      {
        'title': "La beauté cachée de l'architecture Brutaliste",
        'summary': "Comment le béton brut est devenu une déclaration artistique fascinante.",
        'media_type': 'article',
        'pillar': 'exploration',
        'url': 'https://www.dezeen.com/2014/09/10/dezeen-guide-to-brutalist-architecture-owen-hopkins/',
        'thumbnail': 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&q=80',
        'radar_level': 3,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "Aux confins de l'univers : Les Trous Noirs",
        'summary': "Un voyage auditif pour comprendre les phénomènes les plus extrêmes de l'espace.",
        'media_type': 'video',
        'pillar': 'exploration',
        'url': 'https://www.youtube.com/watch?v=f_0TlLtlb3M',
        'thumbnail': 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?w=800&q=80',
        'radar_level': 3,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
      {
        'title': "L'art hypnotique du soufflage de verre",
        'summary': "Observez la transformation du sable en œuvres d'art spectaculaires.",
        'media_type': 'video',
        'pillar': 'exploration',
        'url': 'https://www.youtube.com/watch?v=7M_sC1iIiyM',
        'thumbnail': 'https://images.unsplash.com/photo-1605721200371-331d258ce8b1?w=800&q=80',
        'radar_level': 3,
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)),
      },
    ];

    final feedRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('discovery_feed');

    final batch = _firestore.batch();

    // 1. Delete all existing recommendations first to prevent duplicates
    final existingDocs = await feedRef.get();
    for (final doc in existingDocs.docs) {
      batch.delete(doc.reference);
    }

    // 2. Add the 3 real mock items
    for (final item in mockItems) {
      batch.set(feedRef.doc(), item);
    }
    await batch.commit();
  }
}
