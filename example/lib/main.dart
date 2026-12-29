// ignore_for_file: deprecated_member_use

import 'package:digit_roll/digit_roll.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'digit_roll',
        theme: ThemeData(colorSchemeSeed: Colors.indigo),
        darkTheme: ThemeData(colorSchemeSeed: Colors.indigo, brightness: Brightness.dark),
        home: const BalancePage(),
      );
}

/// Use `NumberFormat.currency` from package:intl in a real app.
String naira(int kobo) {
  final whole = '${kobo ~/ 100}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  return '₦ $whole.${'${kobo % 100}'.padLeft(2, '0')}';
}

class BalancePage extends StatefulWidget {
  const BalancePage({super.key});

  @override
  State<BalancePage> createState() => _BalancePageState();
}

class _BalancePageState extends State<BalancePage> {
  int _kobo = 98765050;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Balance')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 24,
            children: [
              DigitRoll(naira(_kobo), style: Theme.of(context).textTheme.displaySmall),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  FilledButton(onPressed: () => setState(() => _kobo += 1234575), child: const Text('Receive')),
                  OutlinedButton(
                    onPressed: _kobo < 1234575 ? null : () => setState(() => _kobo -= 1234575),
                    child: const Text('Spend'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}
