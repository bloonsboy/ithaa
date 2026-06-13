import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:googleapis_auth/googleapis_auth.dart' show AuthClient;

/// Scopes requis pour Google Sign-In avec accès Calendar.
/// Tous les scopes sont demandés dès le premier login pour éviter les popups multiples.
const List<String> kGoogleScopes = [
  'email',
  'https://www.googleapis.com/auth/userinfo.profile',
  'https://www.googleapis.com/auth/calendar',        // Permission de voir/créer des calendriers
  'https://www.googleapis.com/auth/calendar.events', // Permission d'écrire les événements
];

/// Service d'authentification Google avec support Firebase et Google APIs.
///
/// Ce service gère :
/// - L'authentification Google Sign-In (v6.x API)
/// - La connexion Firebase Auth
/// - La création/mise à jour des documents utilisateur Firestore
/// - La conservation du client HTTP authentifié pour les APIs Google (Calendar)
class AuthService extends ChangeNotifier {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Instance GoogleSignIn avec les scopes requis
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: kGoogleScopes);

  /// L'utilisateur Firebase actuellement connecté.
  User? _currentUser;
  User? get currentUser => _currentUser;

  /// Client HTTP authentifié pour les appels API Google (Calendar, etc.).
  AuthClient? _httpClient;

  /// Token OAuth pour Google APIs (web uniquement).
  static String? webAccessToken;

  /// Indique si l'utilisateur a complété l'onboarding.
  bool _isOnboarded = false;
  bool get isOnboarded => _isOnboarded;

  /// Indique si l'état onboarding a été vérifié côté Firestore.
  bool _isOnboardingChecked = false;
  bool get isOnboardingChecked => _isOnboardingChecked;

  /// Prénom de l'utilisateur extrait du profil Google.
  String? _firstName;
  String? get firstName => _firstName;

  /// Indique si une opération d'authentification est en cours.
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Message d'erreur en cas d'échec.
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  AuthService() {
    // Écoute les changements d'état d'authentification Firebase
    _firebaseAuth.authStateChanges().listen(_onAuthStateChanged);
  }

  /// Callback appelé lors des changements d'état d'authentification.
  void _onAuthStateChanged(User? user) {
    _currentUser = user;
    if (user != null) {
      _isOnboardingChecked = false;
      _refreshUserState(user);
    } else {
      _isOnboarded = false;
      _firstName = null;
      _isOnboardingChecked = true;
    }
    notifyListeners();
  }

  Future<void> _refreshUserState(User user) async {
    try {
      final userDoc = _firestore.collection('users').doc(user.uid);
      final snapshot = await userDoc.get();
      final data = snapshot.data();
      final docOnboarded = data?['isOnboarded'] ?? false;
      _firstName = data?['firstName'] ?? _firstName;

      _isOnboarded = docOnboarded;
      await _updateProfileStatsOnLogin(user.uid);
      _isOnboardingChecked = true;
      notifyListeners();
    } catch (e) {
      debugPrint('AuthService._refreshUserState error: $e');
      _isOnboardingChecked = true;
      notifyListeners();
    }
  }

  Future<void> _updateProfileStatsOnLogin(String uid) async {
    try {
      final statsRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('profile')
          .doc('stats');
      final snapshot = await statsRef.get();
      final data = snapshot.data() ?? {};

      final now = DateTime.now();
      final todayKey = _dateKey(now);
      final yesterdayKey = _dateKey(now.subtract(const Duration(days: 1)));
      final weekKey = _weekKey(now);
      final previousWeekKey = _weekKey(now.subtract(const Duration(days: 7)));

      int activeDays = (data['activeDays'] as int?) ?? 0;
      int activeStreakDays = (data['activeStreakDays'] as int?) ?? 0;
      int consecutiveWeeks = (data['consecutiveWeeks'] as int?) ?? 0;
      final objectivesCompleted = (data['objectivesCompleted'] as int?) ?? 0;

      final lastActiveDate = data['lastActiveDate'] as String?;
      final lastActiveWeek = data['lastActiveWeek'] as String?;

      if (lastActiveDate != todayKey) {
        activeDays += 1;
        if (lastActiveDate == yesterdayKey) {
          activeStreakDays += 1;
        } else {
          activeStreakDays = 1;
        }
      }

      if (activeDays > 0 && activeStreakDays == 0) {
        activeStreakDays = 1;
      }

      if (lastActiveWeek != weekKey) {
        if (lastActiveWeek == previousWeekKey) {
          consecutiveWeeks += 1;
        } else {
          consecutiveWeeks = 1;
        }
      }

      await statsRef.set({
        'activeDays': activeDays,
        'activeStreakDays': activeStreakDays,
        'consecutiveWeeks': consecutiveWeeks,
        'objectivesCompleted': objectivesCompleted,
        'lastActiveDate': todayKey,
        'lastActiveWeek': weekKey,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('AuthService._updateProfileStatsOnLogin error: $e');
    }
  }

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _weekKey(DateTime date) {
    final iso = _isoWeekYearAndNumber(date);
    return '${iso.$1}-W${iso.$2.toString().padLeft(2, '0')}';
  }

  (int, int) _isoWeekYearAndNumber(DateTime date) {
    final adjusted = date.toUtc().add(Duration(days: 4 - (date.weekday == 7 ? 0 : date.weekday)));
    final weekYear = adjusted.year;
    final firstThursday = DateTime.utc(weekYear, 1, 4);
    final diff = adjusted.difference(firstThursday);
    final weekNumber = 1 + (diff.inDays ~/ 7);
    return (weekYear, weekNumber);
  }

  Future<void> incrementObjectivesCompleted(int delta) async {
    if (delta == 0) return;
    final user = _currentUser;
    if (user == null) return;
    final statsRef = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('profile')
        .doc('stats');
    await statsRef.set({
      'objectivesCompleted': FieldValue.increment(delta),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }


  Future<void> refreshOnboardingStatus() async {
    final user = _currentUser;
    if (user == null) {
      return;
    }
    await _refreshUserState(user);
  }

  /// Retourne le client HTTP authentifié pour les appels API Google.
  ///
  /// Utilisé pour Google Calendar API et autres services Google.
  /// Retourne null si l'utilisateur n'est pas connecté.
  AuthClient? get calendarClient => _httpClient;

  /// Connecte l'utilisateur via Google Sign-In.
  ///
  /// Processus (API v6.x) :
  /// 1. Authentifie l'utilisateur via signIn()
  /// 2. Récupère le client HTTP authentifié via extension
  /// 3. Connecte à Firebase Auth
  /// 4. Vérifie/crée le document utilisateur Firestore
  ///
  /// Retourne `true` si la connexion réussit, `false` sinon.
  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (kIsWeb) {
        final GoogleAuthProvider provider = GoogleAuthProvider();
        for (final scope in kGoogleScopes) {
          provider.addScope(scope);
        }
        provider.setCustomParameters({'prompt': 'consent'});

        final UserCredential userCredential =
            await _firebaseAuth.signInWithPopup(provider);

        final OAuthCredential? credential =
            userCredential.credential as OAuthCredential?;
        webAccessToken = credential?.accessToken;

        final User? user = userCredential.user;
        if (user == null) {
          throw Exception('Échec de la connexion Firebase');
        }

        _currentUser = user;
        _firstName = user.displayName?.split(' ').first ?? 'User';

        await _handleFirestoreUserFromFirebase(user);

        _isLoading = false;
        notifyListeners();
        return true;
      }

      // Étape 1 : Authentifier l'utilisateur (API v6.x)
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // L'utilisateur a annulé
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Étape 2 : Récupérer le client HTTP authentifié (CRITIQUE pour Calendar API)
      // Utilise l'extension extension_google_sign_in_as_googleapis_auth
      _httpClient = await _googleSignIn.authenticatedClient();

      // Étape 3 : Obtenir tokens pour Firebase
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Étape 4 : Connexion Firebase
      final UserCredential userCredential =
          await _firebaseAuth.signInWithCredential(credential);

      final User? user = userCredential.user;

      if (user == null) {
        throw Exception('Échec de la connexion Firebase');
      }

      _currentUser = user;

      // Étape 5 : Extraire le prénom
      _firstName = googleUser.displayName?.split(' ').first ?? 'User';

      // Étape 6 : Vérifier/créer le document Firestore
      await _handleFirestoreUser(user, googleUser);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      debugPrint('AuthService.signInWithGoogle error: $e');
      return false;
    }
  }

  /// Gère la création ou mise à jour du document utilisateur Firestore.
  Future<void> _handleFirestoreUser(
    User firebaseUser,
    GoogleSignInAccount googleUser,
  ) async {
    final DocumentReference userDoc =
        _firestore.collection('users').doc(firebaseUser.uid);

    final DocumentSnapshot snapshot = await userDoc.get();

    if (!snapshot.exists) {
      // Nouvel utilisateur : créer le document
      await userDoc.set({
        'id': firebaseUser.uid,
        'email': firebaseUser.email,
        'firstName': googleUser.displayName?.split(' ').first ?? 'User',
        'isOnboarded': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
      });
      _isOnboarded = false;
    } else {
      // Utilisateur existant : mettre à jour lastLogin
      await userDoc.update({
        'lastLogin': FieldValue.serverTimestamp(),
      });

      // Récupérer isOnboarded depuis Firestore
      final data = snapshot.data() as Map<String, dynamic>?;
      _isOnboarded = data?['isOnboarded'] ?? false;
      _firstName = data?['firstName'] ?? _firstName;
    }
  }

  Future<void> _handleFirestoreUserFromFirebase(User firebaseUser) async {
    final DocumentReference userDoc =
        _firestore.collection('users').doc(firebaseUser.uid);

    final DocumentSnapshot snapshot = await userDoc.get();

    if (!snapshot.exists) {
      await userDoc.set({
        'id': firebaseUser.uid,
        'email': firebaseUser.email,
        'firstName': firebaseUser.displayName?.split(' ').first ?? 'User',
        'isOnboarded': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
      });
      _isOnboarded = false;
    } else {
      await userDoc.update({
        'lastLogin': FieldValue.serverTimestamp(),
      });

      final data = snapshot.data() as Map<String, dynamic>?;
      _isOnboarded = data?['isOnboarded'] ?? false;
      _firstName = data?['firstName'] ?? _firstName;
    }
  }

  /// Déconnecte l'utilisateur de Google et Firebase.
  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _googleSignIn.signOut();
      await _firebaseAuth.signOut();

      webAccessToken = null;

      _currentUser = null;
      _httpClient = null;
      _isOnboarded = false;
      _firstName = null;
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
      debugPrint('AuthService.signOut error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Vérifie si l'utilisateur est actuellement connecté.
  bool get isAuthenticated => _currentUser != null;
}