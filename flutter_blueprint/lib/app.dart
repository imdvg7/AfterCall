import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/assets/presentation/assets_screen.dart';
import 'features/contacts/presentation/contacts_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/providers/app_providers.dart';
import 'features/settings/presentation/settings_screen.dart';

class AfterCallApp extends ConsumerStatefulWidget {
  const AfterCallApp({super.key});

  @override
  ConsumerState<AfterCallApp> createState() => _AfterCallAppState();
}

class _AfterCallAppState extends ConsumerState<AfterCallApp>
    with WidgetsBindingObserver {
  int _currentIndex = 0;

  static const List<Widget> _screens = <Widget>[
    HomeScreen(),
    AssetsScreen(),
    SettingsScreen(),
    ContactsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncPendingBackgroundEvents());
    }
  }

  Future<void> _syncPendingBackgroundEvents() async {
    ref.invalidate(whatsappAutoSendEnabledProvider);
    try {
      final imported = await ref
          .read(offlineSyncServiceProvider)
          .pullPendingEventsFromNative();
      if (imported > 0) {
        ref.invalidate(dailySmsCountProvider);
      }
    } catch (err) {
      debugPrint('AfterCall resume sync skipped: $err');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AfterCall',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFECEFF4))),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (int index) {
              setState(() => _currentIndex = index);
            },
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.layers_outlined),
                selectedIcon: Icon(Icons.layers),
                label: 'Assets',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune),
                label: 'Rules',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Contacts',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
