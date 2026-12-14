import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/CategoryModel.dart';

class CategoryStorage {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection('Categories');

  Future<List<CategoryModel>> getCategories(String userId) async {
    final snapshot = await _categories
        .where('userId', isEqualTo: userId)
        .get();

    return snapshot.docs
        .map((doc) => CategoryModel.fromJson({...doc.data(), 'id': doc.id}))
        .toList();
  }

  Future<CategoryModel> addCategory({
    required String userId,
    required String name,
    required String icon,
    required String colorHex,
    required CategoryType type,
  }) async {
    final docRef = _categories.doc();
    final category = CategoryModel(
      id: docRef.id,
      name: name,
      icon: icon,
      colorHex: colorHex,
      type: type,
    );

    await docRef.set({...category.toJson(), 'userId': userId});
    return category;
  }

  Future<void> updateCategory({
    required String categoryId,
    required String name,
    required String icon,
    required String colorHex,
    required CategoryType type,
  }) async {
    await _categories.doc(categoryId).update({
      'name': name,
      'icon': icon,
      'colorHex': colorHex,
      'type': type.name,
    });
  }

  Future<void> deleteCategory(String categoryId) async {
    await _categories.doc(categoryId).delete();
  }
}
