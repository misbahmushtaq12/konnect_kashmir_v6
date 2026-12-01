/// Run around every test file.
library;

import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:konnect_kashmir/services/home_banners_controller.dart';
import 'package:konnect_kashmir/widgets/category_thumbnail.dart';

import 'support/fake_photo_images.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Service photos and banners never use the network (or the phone's cache) in
  // a test.
  CategoryImages.factory = (_) => MemoryImage(kTestPng);
  HomeBannerImages.factory = (_) => MemoryImage(kTestPng);
  await testMain();
}
