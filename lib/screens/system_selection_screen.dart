import 'package:flutter/material.dart';

import '../core/hvac_system_type.dart';
import 'dashboard_screen.dart';

class SystemSelectionScreen extends StatelessWidget {
  const SystemSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final systems = HvacSystemType.values;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'HVAC Control Center',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1100 ? 3 : width >= 760 ? 2 : 1;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select HVAC System', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Choose which system you want to monitor before opening the dashboard.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    GridView.count(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: width >= 760 ? 1.35 : 1.2,
                      children: systems
                          .map(
                            (type) => _SystemTypeCard(
                              type: type,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DashboardScreen(systemType: type),
                                  ),
                                );
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SystemTypeCard extends StatelessWidget {
  const _SystemTypeCard({
    required this.type,
    required this.onTap,
  });

  final HvacSystemType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F2F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(type.icon, color: const Color(0xFF0F4C5C)),
              ),
              const SizedBox(height: 12),
              Text(type.displayName, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                type.description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                    ),
              ),
              const Spacer(),
              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Open Dashboard',
                    style: TextStyle(
                      color: Color(0xFF0F4C5C),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 18, color: Color(0xFF0F4C5C)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
