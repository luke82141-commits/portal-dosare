import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tema_service.dart';

/// Butonul soare/lună: tema de zi sau de noapte (macheta 7-tema).
class ComutatorTema extends StatelessWidget {
  const ComutatorTema({super.key});

  @override
  Widget build(BuildContext context) {
    final noapte = temaNoapte;
    Widget buton(IconData icon, bool activ, String eticheta, bool valoare) =>
        Tooltip(
          message: eticheta,
          child: Semantics(
            button: true,
            selected: activ,
            label: eticheta,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => TemaService.instance.alege(valoare),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 32,
                height: 26,
                decoration: BoxDecoration(
                  color: activ
                      ? (noapte ? AppColors.outline : AppColors.card)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: activ && !noapte
                      ? const [
                          BoxShadow(
                            color: Color(0x26101828),
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: activ
                      ? (noapte
                            ? AppColors.onPrimaryContainer
                            : AppColors.accent)
                      : AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          buton(Icons.light_mode_outlined, !noapte, 'Temă de zi', false),
          const SizedBox(width: 2),
          buton(Icons.dark_mode_outlined, noapte, 'Temă de noapte', true),
        ],
      ),
    );
  }
}
