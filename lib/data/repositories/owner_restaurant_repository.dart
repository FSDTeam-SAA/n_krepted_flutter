import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../models/deal_model.dart';

class OwnerDashboardStats {
  final int totalViews;
  final int totalCheckIns;
  final int totalCustomers;
  final int totalDeals;
  final int totalReviews;
  final int activeDeals;

  const OwnerDashboardStats({
    this.totalViews = 0,
    this.totalCheckIns = 0,
    this.totalCustomers = 0,
    this.totalDeals = 0,
    this.totalReviews = 0,
    this.activeDeals = 0,
  });

  factory OwnerDashboardStats.fromJson(Map<String, dynamic> json) {
    return OwnerDashboardStats(
      totalViews: (json['totalViews'] as num?)?.toInt() ?? 0,
      totalCheckIns: (json['totalCheckIns'] as num?)?.toInt() ?? 0,
      totalCustomers: (json['totalCustomers'] as num?)?.toInt() ?? 0,
      totalDeals: (json['totalDeals'] as num?)?.toInt() ?? 0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      activeDeals: (json['activeDeals'] as num?)?.toInt() ?? 0,
    );
  }
}

class OwnerRestaurantRepository {
  final ApiClient apiClient;

  OwnerRestaurantRepository({required this.apiClient});

  Future<FormData> _restaurantFormData(Map<String, dynamic> payload) async {
    final fields = Map<String, dynamic>.from(payload);
    final imageFiles =
        (fields.remove('imageFiles') as List?)?.whereType<XFile>().toList() ??
        <XFile>[];
    fields['location'] = jsonEncode(fields['location']);
    fields['existingImages'] = jsonEncode(
      (fields['existingImages'] as List?)?.whereType<String>().toList() ??
          const <String>[],
    );

    fields['photoCategories'] = jsonEncode(fields['photoCategories'] ?? []);
    if (fields['openingHours'] != null) {
      fields['openingHours'] = jsonEncode(fields['openingHours']);
    }
    if (fields['offers'] != null) {
      fields['offers'] = jsonEncode(fields['offers']);
    }
    final drafts = (fields.remove('signatureDishes') as List?) ?? [];
    fields['restaurantImageCount'] = imageFiles.length;
    final signatureDishes = <Map<String, dynamic>>[];
    for (final draft in drafts) {
      final dish = Map<String, dynamic>.from(draft as Map);
      final photos = (dish.remove('imageFiles') as List).cast<XFile>();
      dish['imageIndexes'] = List.generate(
        photos.length,
        (i) => imageFiles.length + i,
      );
      imageFiles.addAll(photos);
      signatureDishes.add(dish);
    }
    if (drafts.isNotEmpty) {
      fields['signatureDishes'] = jsonEncode(signatureDishes);
    }

    final formData = FormData.fromMap(fields);
    for (final image in imageFiles) {
      formData.files.add(
        MapEntry(
          'images',
          MultipartFile.fromBytes(
            await image.readAsBytes(),
            filename: image.name,
          ),
        ),
      );
    }
    return formData;
  }

  Future<FormData> _dishFormData(Map<String, dynamic> payload) async {
    final fields = Map<String, dynamic>.from(payload);
    if (fields['tags'] != null) fields['tags'] = jsonEncode(fields['tags']);
    final imageFiles =
        (fields.remove('imageFiles') as List?)?.whereType<XFile>().toList() ??
        const <XFile>[];
    fields['existingImages'] = jsonEncode(
      (fields['existingImages'] as List?)?.whereType<String>().toList() ??
          const <String>[],
    );
    fields['ingredients'] = jsonEncode(
      (fields['ingredients'] as List?)?.whereType<String>().toList() ??
          const <String>[],
    );
    final formData = FormData.fromMap(fields);
    for (final image in imageFiles) {
      formData.files.add(
        MapEntry(
          'images',
          MultipartFile.fromBytes(
            await image.readAsBytes(),
            filename: image.name,
          ),
        ),
      );
    }
    return formData;
  }

  Future<DealModel?> getMyRestaurant() async {
    final response = await apiClient.get(ApiConstants.ownerRestaurant);
    if (response.data != null &&
        response.data['restaurant'] is Map<String, dynamic>) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    return null;
  }

  Future<OwnerDashboardStats> getDashboardStats() async {
    final response = await apiClient.get(ApiConstants.dashboardStats);
    final data = response.data?['data'];
    if (data is Map<String, dynamic>) {
      return OwnerDashboardStats.fromJson(data);
    }
    return const OwnerDashboardStats();
  }

  Future<DealModel> submitRestaurant(Map<String, dynamic> payload) async {
    final response = await apiClient.post(
      ApiConstants.ownerRestaurant,
      data: await _restaurantFormData(payload),
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Restaurant konnte nicht eingereicht werden');
  }

  Future<DealModel> resubmitRestaurant(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.put(
      '${ApiConstants.ownerRestaurant}/$id',
      data: await _restaurantFormData(payload),
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Restaurant konnte nicht erneut eingereicht werden');
  }

  Future<DealModel> updateRestaurant(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.put(
      '${ApiConstants.adminRestaurants}/$id',
      data: await _restaurantFormData(payload),
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Restaurantangaben konnten nicht aktualisiert werden');
  }

  Future<DealModel> addDish(
    String restaurantId,
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.post(
      '${ApiConstants.restaurants}/$restaurantId/dishes',
      data: await _dishFormData(payload),
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Gericht konnte nicht hinzugefügt werden');
  }

  Future<DealModel> updateDish(
    String restaurantId,
    String dishId,
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.put(
      '${ApiConstants.restaurants}/$restaurantId/dishes/$dishId',
      data: await _dishFormData(payload),
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Gericht konnte nicht aktualisiert werden');
  }

  /// Uploads [file] (one PDF or image) as the restaurant's menu, replacing any.
  Future<DealModel> uploadMenu(
    String restaurantId,
    XFile file,
    String mimeType,
  ) async {
    final formData = FormData();
    formData.files.add(
      MapEntry(
        'menu',
        MultipartFile.fromBytes(
          await file.readAsBytes(),
          filename: file.name,
          contentType: DioMediaType.parse(mimeType),
        ),
      ),
    );
    final response = await apiClient.post(
      '${ApiConstants.restaurants}/$restaurantId/menu',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Speisekarte konnte nicht hochgeladen werden');
  }

  Future<DealModel> deleteMenu(String restaurantId) async {
    final response = await apiClient.delete(
      '${ApiConstants.restaurants}/$restaurantId/menu',
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Speisekarte konnte nicht entfernt werden');
  }

  Future<DealModel> deleteDish(String restaurantId, String dishId) async {
    final response = await apiClient.delete(
      '${ApiConstants.restaurants}/$restaurantId/dishes/$dishId',
    );
    if (response.data != null && response.data['restaurant'] != null) {
      return DealModel.fromJson(response.data['restaurant']);
    }
    throw Exception('Gericht konnte nicht gelöscht werden');
  }
}
