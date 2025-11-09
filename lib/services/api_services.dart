import 'package:dio/dio.dart';

class ApiService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://staging.chamberofsecrets.8club.co/v1',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  Future<List<dynamic>> getExperiences() async {
    try {
      final response = await _dio.get('/experiences', queryParameters: {'active': true});

      if (response.statusCode == 200 && response.data != null && response.data['data'] != null) {
        final experiences = response.data['data']['experiences'] as List;
        return experiences;
      } else {
        throw Exception('Unexpected response: ${response.statusCode} - ${response.data}');
      }
    } on DioException catch (e) {
      // Handle different Dio errors
      final errorMessage = switch (e.type) {
        DioExceptionType.connectionTimeout => 'Connection timeout. Please check your network.',
        DioExceptionType.receiveTimeout => 'Server took too long to respond.',
        DioExceptionType.badResponse => 'Bad response: ${e.response?.statusCode} - ${e.response?.data}',
        DioExceptionType.unknown => 'Network error. Check your internet connection.',
        _ => 'Unexpected error occurred.',
      };
      rethrow; // Re-throw so UI can handle it if needed
    } catch (e) {
      rethrow;
    }
  }
}
