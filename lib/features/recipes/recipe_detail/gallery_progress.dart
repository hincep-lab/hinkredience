part of '../recipe_detail_screen.dart';

/// Fotografie receptu v mřížce; ťuknutím na celou obrazovku.
class _GalleryTab extends StatelessWidget {
  const _GalleryTab({required this.recipe, this.onManage});

  final Recipe recipe;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final photos = recipe.photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (photos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.l),
            child: Text(
              'Recept zatím nemá žádnou fotografii.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisSpacing: AppSpace.s,
              crossAxisSpacing: AppSpace.s,
            ),
            itemCount: photos.length,
            itemBuilder: (context, i) => ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.m),
              child: GestureDetector(
                onTap: () => openPhotoViewer(context, photos, initialIndex: i),
                child: RecipePhotoView(photo: photos[i]),
              ),
            ),
          ),
        if (onManage != null) ...[
          const SizedBox(height: AppSpace.m),
          OutlinedButton.icon(
            onPressed: onManage,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Spravovat fotografie'),
          ),
        ],
      ],
    );
  }
}

const _ingredientSectionNames = {
  'korpus',
  'krém',
  'poleva',
  'těsto',
  'náplň',
  'omáčka',
  'zálivka',
  'glazura',
  'posyp',
  'nálev',
  'na potření',
  'na podávání',
};

/// Některé recepty mají skupinu na začátku poznámky, např. „Krém; změklé“.
({String? heading, String detail}) _ingredientAnnotation(String note) {
  final divider = note.indexOf(';');
  final before = (divider < 0 ? note : note.substring(0, divider)).trim();
  if (!_ingredientSectionNames.contains(before.toLowerCase())) {
    return (heading: null, detail: note);
  }
  return (
    heading: before,
    detail: divider < 0 ? '' : note.substring(divider + 1).trim(),
  );
}

class _RecipeProgress extends StatelessWidget {
  const _RecipeProgress({
    required this.label,
    required this.count,
    required this.total,
  });
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final color = count == total ? AppColors.success : AppColors.copperGold;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ChecklistBar(
                value: count / total,
                color: color,
                background: AppColors.outlineSoft,
                height: 5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              '$label $count/$total',
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
