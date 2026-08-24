import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Comprehensive Development Diagnostic Banner executing real-time Firestore Read & Write tests.
class BackendDiagnosticWidget extends StatefulWidget {
  const BackendDiagnosticWidget({super.key});

  @override
  State<BackendDiagnosticWidget> createState() => _BackendDiagnosticWidgetState();
}

class _BackendDiagnosticWidgetState extends State<BackendDiagnosticWidget> {
  bool _isTesting = true;
  bool _firestoreWriteSuccess = false;
  bool _firestoreReadSuccess = false;
  bool _listenerActive = false;
  String _lastSyncTimestamp = 'Initializing...';
  String? _errorMessage;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _diagnosticSub;

  @override
  void initState() {
    super.initState();
    _runFirestoreDiagnosticTest();
  }

  @override
  void dispose() {
    _diagnosticSub?.cancel();
    super.dispose();
  }

  Future<void> _runFirestoreDiagnosticTest() async {
    if (!mounted) return;
    setState(() {
      _isTesting = true;
      _errorMessage = null;
    });

    try {
      if (Firebase.apps.isEmpty) {
        throw Exception('Firebase.initializeApp() has not been called.');
      }

      final firestore = FirebaseFirestore.instance;
      final user = FirebaseAuth.instance.currentUser;
      final uid = user?.uid ?? 'anon_${DateTime.now().millisecondsSinceEpoch}';
      final docId = 'diag_$uid';
      final docRef = firestore.collection('connectionDiagnostics').doc(docId);

      // 1. Perform REAL Firestore WRITE
      debugPrint('[LOCALPRO DIAGNOSTIC] Attempting Firestore WRITE to connectionDiagnostics/$docId...');
      await docRef.set({
        'uid': uid,
        'platform': 'flutter_mobile',
        'testedAt': FieldValue.serverTimestamp(),
        'status': 'active',
      }, SetOptions(merge: true));

      _firestoreWriteSuccess = true;
      debugPrint('[LOCALPRO DIAGNOSTIC] Firestore WRITE SUCCESS.');

      // 2. Perform REAL Firestore READ
      debugPrint('[LOCALPRO DIAGNOSTIC] Attempting Firestore READ from connectionDiagnostics/$docId...');
      final snap = await docRef.get();
      if (snap.exists) {
        _firestoreReadSuccess = true;
        debugPrint('[LOCALPRO DIAGNOSTIC] Firestore READ SUCCESS.');
      } else {
        throw Exception('Document written to connectionDiagnostics/$docId but not found on read.');
      }

      // 3. Attach REALTIME LISTENER
      _diagnosticSub?.cancel();
      _diagnosticSub = docRef.snapshots().listen(
        (docSnap) {
          if (!mounted) return;
          setState(() {
            _listenerActive = true;
            _lastSyncTimestamp = DateTime.now().toIso8601String().substring(11, 19);
          });
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _listenerActive = false;
            _errorMessage = 'Listener Error: $err';
          });
          debugPrint('[LOCALPRO DIAGNOSTIC] Realtime listener error: $err');
        },
      );

      if (mounted) {
        setState(() {
          _isTesting = false;
          _lastSyncTimestamp = DateTime.now().toIso8601String().substring(11, 19);
        });
      }
    } catch (e) {
      debugPrint('[LOCALPRO DIAGNOSTIC ERROR] $e');
      if (mounted) {
        setState(() {
          _isTesting = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isFirebaseConnected = Firebase.apps.isNotEmpty;
    final String projectId = isFirebaseConnected ? Firebase.app().options.projectId : 'DISCONNECTED';
    final user = isFirebaseConnected ? FirebaseAuth.instance.currentUser : null;
    final bool isAuthConnected = user != null;
    final String uid = user?.uid ?? 'NO_AUTH_USER';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _errorMessage != null
              ? const Color(0xFFEF4444)
              : (_firestoreWriteSuccess && _firestoreReadSuccess ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B)),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _errorMessage != null
                    ? Icons.error_outline_rounded
                    : (_firestoreWriteSuccess ? Icons.cloud_done_rounded : Icons.sync),
                color: _errorMessage != null
                    ? const Color(0xFFEF4444)
                    : (_firestoreWriteSuccess ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B)),
                size: 18,
              ),
              const SizedBox(width: 8),
              const Text(
                'LOCAL PRO BACKEND DIAGNOSTIC',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white70, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _runFirestoreDiagnosticTest,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Project: $projectId', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
              Text(
                'Auth: ${isAuthConnected ? "CONNECTED" : "NOT CONNECTED"}',
                style: TextStyle(
                  color: isAuthConnected ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Firestore Write: ${_firestoreWriteSuccess ? "SUCCESS" : "FAILED"}',
                style: TextStyle(
                  color: _firestoreWriteSuccess ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Firestore Read: ${_firestoreReadSuccess ? "SUCCESS" : "FAILED"}',
                style: TextStyle(
                  color: _firestoreReadSuccess ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Listener: ${_listenerActive ? "CONNECTED" : "DISCONNECTED"}',
                style: TextStyle(
                  color: _listenerActive ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                  fontSize: 11,
                ),
              ),
              Text(
                'Last Sync: $_lastSyncTimestamp',
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'UID: $uid',
            style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10, fontFamily: 'monospace'),
            overflow: TextOverflow.ellipsis,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF451A1A),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'ERROR: $_errorMessage',
                style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 10, fontFamily: 'monospace'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
