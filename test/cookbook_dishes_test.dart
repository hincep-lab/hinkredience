import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/best_buy.dart';
import 'package:hinkredience/core/cookbook_dishes.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/core/week_menu.dart';
import 'package:hinkredience/data/recipe.dart';

final today = DateTime(2026, 12, 22); // úterý

PriceOffer offer(String chain, String product, double price, {int to = 24}) =>
    PriceOffer(
      id: '$chain-$product',
      chain: chain,
      product: product,
      price: price,
      validTo: DateTime(2026, 12, to),
      sourceUrl: '',
      verified: true,
    );

Recipe recipe(
  String title,
  String category,
  List<(String, double?, String)> items, {
  double servings = 6,
  String yieldUnit = 'porce',
}) => Recipe(
  id: title,
  title: title,
  category: category,
  servings: servings,
  yieldUnit: yieldUnit,
  createdAt: today,
  updatedAt: today,
  ingredients: [
    for (final (i, item) in items.indexed)
      Ingredient(id: '$i', name: item.$1, quantity: item.$2, unit: item.$3),
  ],
);

void main() {
  final krkovice = recipe('Krkovice na cibuli', 'Vepřové a mleté maso', [
    ('Vepřová krkovice bez kosti', 1200, 'g'),
    ('Cibule', 3, 'ks'),
    ('Rohlík', 2, 'ks'),
    ('Sůl', null, ''),
  ]);

  test('vlastní recept s hlavní surovinou v akci, přepočtený na 4 porce', () {
    final found = cookbookDishesFromSales(
      [krkovice],
      [
        offer('penny', 'Vepřová krkovice bez kosti', 64.9),
        offer('penny', 'Brambory Keřkovský rohlíček', 54.9),
        offer('tesco', 'Cibule kuchyňská žlutá', 12.9),
      ],
      today,
    );
    // V Tescu je jen cibule, to na jídlo nestačí; rohlík není brambora.
    expect(found, hasLength(1));
    expect(found.single.chain, 'penny');
    expect(found.single.dish.recipeId, krkovice.id);
    expect(found.single.onSale.keys, ['veprove']);
    expect(found.single.dish.ingredients.first.quantity, closeTo(800, 0.01));
  });

  test('kus masa musí sedět a možnosti „nebo“ se berou obě', () {
    final cheeks = recipe('Hovězí líčka', 'Hovězí maso', [
      ('Hovězí líčka', 900, 'g'),
    ]);
    final chicken = recipe('Kuře s rýží', 'Drůbež a králík', [
      ('Kuřecí stehenní řízky nebo prsa', 600, 'g'),
    ]);
    final found = cookbookDishesFromSales(
      [cheeks, chicken],
      [
        offer('jip', 'Hovězí zadní bez kosti', 199),
        offer('jip', 'Kuřecí prsa', 99),
      ],
      today,
    );
    expect(found.map((d) => d.dish.title), ['Kuře s rýží']);
  });

  test('přílohy, dezerty a recepty na kusy se do jídelníčku neberou', () {
    final offers = [offer('jip', 'Brambory konzumní', 20)];
    expect(
      cookbookDishesFromSales(
        [
          recipe('Hranolky', 'Přílohy', [('Brambory', 800, 'g')]),
          recipe('Placky', 'Bezmasá jídla', [
            ('Brambory', 800, 'g'),
          ], yieldUnit: 'ks'),
          // Masové jídlo jen s levnými bramborami není nabídka.
          recipe('Pečená stehna', 'Drůbež a králík', [
            ('Kuřecí stehna', 6, 'ks'),
            ('Brambory', 1500, 'g'),
          ]),
        ],
        offers,
        today,
      ),
      isEmpty,
    );
  });

  test('akce platná v den vaření má přednost, jinak nakoupit předem', () {
    final all = dishesFromSales([
      offer('tesco', 'Vepřová pečeně bez kosti', 80),
      offer('tesco', 'Brambory', 15),
      offer('tesco', 'Kuřecí prsa', 90),
      offer('jip', 'Mleté vepřové maso', 90, to: 29),
      offer('jip', 'Hovězí plec', 200, to: 29),
    ], today);
    final menu = buildWeekMenu(all, today, days: 6);
    for (final cook in menu.cooks) {
      expect(cook.buyAhead, !cook.item.activeOn(cook.slots.first.day));
      expect(cook.buyAhead, isFalse, reason: cookLabel(cook));
    }
    final tesco = buildWeekMenu(menuCandidates(all, chain: 'tesco'), today);
    expect(tesco.chains.keys, ['tesco']);
    expect(tesco.cooks.first.buyAhead, isFalse);
    expect(tesco.cooks.last.buyAhead, isTrue);
  });

  test('jen z kuchařky a bez vestavěného dvojníka', () {
    final offers = [offer('penny', 'Vepřová krkovice bez kosti', 65)];
    final twin = recipe(
      'Pečená krkovice s bramborami a cibulí',
      'Vepřové a mleté maso',
      [('Vepřová krkovice', 1000, 'g')],
    );
    final all = [
      ...dishesFromSales(offers, today),
      ...cookbookDishesFromSales([twin], offers, today),
    ];
    final mixed = menuCandidates(all);
    expect(mixed.where((c) => c.dish.title == twin.title), hasLength(1));
    expect(mixed.length, greaterThan(1));
    expect(
      menuCandidates(all, onlyCookbook: true).single.dish.recipeId,
      twin.id,
    );
  });

  test('jídelníček pozná ceny s kartou, kterou uživatel nemá', () {
    final menu = buildWeekMenu(
      dishesFromSales([
        PriceOffer(
          id: 'k',
          chain: 'tesco',
          product: 'Kuřecí prsa',
          price: 90,
          validTo: DateTime(2026, 12, 29),
          sourceUrl: '',
          verified: true,
          kind: 'loyalty',
        ),
      ], today),
      today,
    );
    expect(menu.missingCards(const {}), {'tesco'});
    expect(menu.missingCards(const {'tesco'}), isEmpty);
  });
}
