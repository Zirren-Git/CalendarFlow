import 'package:flow/cubits/settings.dart';
import 'package:flow/theme.dart';
import 'package:flow/ui/planner/theme/planner_palettes.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// One design shown as a small UI mock: the canvas, an accent header strip,
/// the design's swatches, and a check mark when it is selected.
///
/// The card renders at the design's own fixed brightness, so what the user
/// sees is what the design paints. It is presentation only: it reads the
/// settings for the custom design's colours and writes nothing.
class DesignPreviewCard extends StatelessWidget {
  /// The design to preview: a palette id, or [kCustomDesign].
  final String design;

  /// Whether this design is the one the user picked.
  final bool selected;

  /// Called when the card is tapped.
  final VoidCallback onTap;

  const DesignPreviewCard({
    super.key,
    required this.design,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // The custom design's colours are read live, so the preview follows the
    // colour rows while the user picks them.
    final settings = SettingsCubit.maybeOf(context)?.state;
    final isCustom = design == kCustomDesign;
    final custom = customColorsFromSettings(
      settings?.customPrimary ?? kCustomDefaultPrimaryHex,
      settings?.customAccent ?? kCustomDefaultAccentHex,
    );
    final tokens = isCustom
        // The custom design always renders light: it is fixed like every
        // other design, and its colours are the user's own.
        ? plannerSurfaces(brightness: Brightness.light)
            .copyWith(accent: custom.primary)
        : plannerTokensFor(design);
    final palette = isCustom ? null : plannerPaletteFor(design);
    final headerColor = isCustom ? custom.primary : palette!.primary;
    final gradient = isCustom && (settings?.customGradient ?? false)
        ? customDesignGradient(custom)
        : null;
    return Semantics(
      button: true,
      selected: selected,
      label: designDisplayName(context, design),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: plannerSpring,
          width: 132,
          decoration: BoxDecoration(
            color: tokens.canvas,
            borderRadius: BorderRadius.circular(plannerCardRadius),
            border: Border.all(
              color: selected ? tokens.accent : tokens.hairline,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The accent header strip: the design's main colour, the same
              // colour a themed screen marks its interactive areas with.
              Container(
                height: 26,
                decoration: BoxDecoration(
                  color: gradient == null ? headerColor : null,
                  gradient: gradient,
                ),
                child: selected
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: PhosphorIcon(
                            PhosphorIconsFill.check,
                            size: 16,
                            color: tokens.onAccent,
                          ),
                        ),
                      )
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The card surface with a hairline edge, the shape every
                    // card in a themed screen takes.
                    Container(
                      height: 24,
                      decoration: BoxDecoration(
                        color: tokens.card,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: tokens.hairline),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final color in [
                          headerColor,
                          isCustom ? custom.accent : palette!.secondary,
                          tokens.card,
                          tokens.text,
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(color: tokens.hairline),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      designDisplayName(context, design),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The designs as one horizontally scrollable row of [DesignPreviewCard]s,
/// the picker both Settings and Onboarding use.
class DesignPreviewGrid extends StatelessWidget {
  /// The stored design id. An empty value resolves to the default palette.
  final String selected;

  /// Called with the design id the user tapped.
  final ValueChanged<String> onSelect;

  const DesignPreviewGrid({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // The curated palettes first, then the custom design, so the same list
    // every picker shows comes from one place.
    final designs = getThemes();
    // A stored empty design resolves to the default palette, so the default
    // card shows as selected instead of nothing being selected.
    final current = selected.isEmpty ? designs.first : selected;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final design in designs)
          DesignPreviewCard(
            design: design,
            selected: design == current,
            onTap: () => onSelect(design),
          ),
      ],
    );
  }
}
