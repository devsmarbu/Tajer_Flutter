import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tajer/utils/app_navigation.dart';
import 'package:tajer/utils/app_strings.dart';

Future<String?> showCommentDialog(BuildContext context) async {
  final TextEditingController commentController = TextEditingController();

  await showDialog(
    context: context,
    barrierDismissible: false, // Prevent closing by tap outside
    builder: (context) {
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
               Text(
                AppStrings.appAddComment.toUpperCase().tr,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                decoration: InputDecoration(
                  hintText: AppStrings.app_error_enter_other_info.tr,
                  hintStyle: const TextStyle(color: Colors.grey),
                  border: const UnderlineInputBorder(),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.black54),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.black87,
                      backgroundColor: Colors.grey.shade200,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () {
                      AppNavigation.safeBack(context: context); // close without result
                    },
                    child: Text(AppStrings.appCancel.toUpperCase().tr),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () {
                      final text = commentController.text.trim();
                      AppNavigation.safeBack(
                        context: context,
                        result: text.isNotEmpty ? text : null,
                      );
                    },
                    child: Text(AppStrings.appAddComment.toUpperCase().tr),
                  ),
                ],
              )
            ],
          ),
        ),
      );
    },
  );
}