import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sobremesa/main.dart';

void main() {
  testWidgets('Retoma la receta y registra ingredientes y sobras una sola vez', (tester) async {
    SharedPreferences.setMockInitialValues({
      'sobremesa.pantry.v1':jsonEncode({'history':[], 'items':[const PantryItem('Arroz',amount:500,unit:'g').toJson()]})
    });
    await tester.binding.setSurfaceSize(const Size(1100,900));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    Future<void> tap(Finder f)async{
      await tester.ensureVisible(f.first);
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }
    Future<void> open()async{
      final home=tester.widget<HomePage>(find.byType(HomePage));
      home.onChef(home.journal.findRecipe('arroz-curry')!);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SobremesaApp());
    await tester.pumpAndSettle();
    await open();
    await tap(find.text('Arroz'));
    await tap(find.text('Siguiente paso'));
    await tap(find.text('Siguiente paso'));
    await tap(find.text('Iniciar 05:00'));
    await tap(find.text('Iniciar 05:00'));
    await tap(find.text('Pausar'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open();
    expect(find.text('Paso 3 de 6'),findsOneWidget);
    expect(find.text('Paso 3 · 5 min (2)'),findsOneWidget);
    await tap(find.text('Continuar'));
    for(var i=0;i<3;i++){await tap(find.text('Siguiente paso'));}
    await tap(find.text('Terminar receta'));
    await tap(find.text('2 raciones servidas').last);
    await tap(find.text('1 raciones servidas').last);
    await tap(find.text('Confirmar uso'));
    final prefs=await SharedPreferences.getInstance();
    final stock=jsonDecode(prefs.getString('sobremesa.pantry.v1')!);
    expect(stock['items'][0]['amount'],350);
    expect(stock['items'][1]['amount'],1);
    expect(stock['chefReceipts'],hasLength(1));
    expect(jsonDecode(prefs.getString('sobremesa.chef.v1')!),isEmpty);
  });
}
