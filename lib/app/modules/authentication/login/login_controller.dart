import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:tajer/app/data/events/app_analytics_service.dart';
import 'package:tajer/app/modules/authentication/socialController/social_controller.dart';
import 'package:tajer/app/modules/authentication/splash/controller/splash_controller.dart';
import 'package:tajer/common/functions/app_function.dart';
import 'package:tajer/utils/app_strings.dart';
import 'package:tiktok_events_sdk/tiktok_events_sdk.dart';
import '../../../../common/widgets/app_dialog.dart';
import '../../../../utils/base_response.dart';
import '../../../../utils/pref_store.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/service/authentication_api_client.dart';
import '../../otp_verification_screen/view/otp_verification_screen.dart';
import 'login_data.dart';
import 'package:firebase_analytics/firebase_analytics.dart';


class LoginController extends GetxController {

  final pref = PrefStore();
  late RxBool isEmail = true.obs;

  LoginController({required this.isEmail});
  final controllerSocial = Get.put(SocialController());

  final _apiClient = AuthenticationApiClient();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  final emailError = ''.obs;
  final phoneError = ''.obs;
  final passwordError = ''.obs;
  final isLoading = false.obs;
  final workEmailMsg = ''.obs;

  final isFormValid = false.obs;
  final selectedCountryCode = "+91-in".obs;

  /// Whether the user has toggled "Login with OTP" (email OTP mode)
  final isLoginWithOtp = false.obs;

  String deviceType = Platform.isAndroid ? "1" : "0";


  @override
  void onInit() {
    // TODO: implement onInit
    super.onInit();
    debugPrint('this is login controller page ${PrefStore().loadString(AppConstants.sessionId)}');
    emailController.addListener(() {
      validateEmail(emailController.text);
    });

    passwordController.addListener(() {
      validatePassword(passwordController.text);
    });

    phoneController.addListener(() {
      validatePhone(phoneController.text);
    });

    final args = Get.arguments;

    if (args != null &&
        args["msg"] != null &&
        args["msg"].toString().trim().isNotEmpty) {

      workEmailMsg.value = args["msg"].toString();

      debugPrint(" Work Email Msg: ${workEmailMsg.value}");

      Future.delayed(const Duration(milliseconds: 500), () {
        final ctx = Get.context;
        if (ctx != null) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(
              content: Text(workEmailMsg.value),
              backgroundColor: Colors.black,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(12),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      });
    }
  }




  void validateEmail(String value, {bool isSubmit = false}) {
    emailError.value = "";

    final trimmed = value.trim();

    if (trimmed.isEmpty) {
      if (isSubmit) {
        emailError.value = AppStrings.emailCanNotBeEmpty.tr;
      }
    } else if (!GetUtils.isEmail(trimmed)) {
      emailError.value = AppStrings.pleaseEnterValidEmail.tr;
    }

    checkFormValid();
  }

  void validatePhone(String value, {bool isSubmit = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (isSubmit) {
        phoneError.value = "Please enter valid phone number";
      } else {
        phoneError.value = "";
      }
    } else if (trimmed.length < 10) {
      phoneError.value = "Please enter valid phone number";
    } else {
      phoneError.value = "";
    }
    checkFormValid();
  }

  void validatePassword(String value, {bool isSubmit = false}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (isSubmit) {
        passwordError.value = AppStrings.pleaseEnterPassword.tr;
      } else {
        passwordError.value = "";
      }
    } else if (trimmed.length < 6) {
      passwordError.value = "Password must be at least 6 characters";
    } else {
      passwordError.value = "";
    }
    checkFormValid();
  }

  void checkFormValid() {
    if (isEmail.value) {
      if (isLoginWithOtp.value) {
        // OTP mode: only email is required
        isFormValid.value =
            emailError.value.isEmpty &&
            emailController.text.trim().isNotEmpty;
      } else {
        isFormValid.value =
            emailError.value.isEmpty &&
                passwordError.value.isEmpty &&
                emailController.text.trim().isNotEmpty &&
                passwordController.text.trim().isNotEmpty;
      }
    } else {
      isFormValid.value =
          phoneError.value.isEmpty &&
              phoneController.text.trim().isNotEmpty;
    }
  }

  void resetPassword() {
    Get.toNamed(AppRoutes.forgotPassword, arguments: {"isEmail": true});
  }

  void continueWithPhone() {
    isEmail.value = !isEmail.value;
    checkFormValid();
  }

  void goToRegister() {
    Get.toNamed(AppRoutes.signUp);
  }

  /// 🔹 Check all fields manually on login button
  bool validateAll() {
    if (isEmail.value) {
      validateEmail(emailController.text, isSubmit: true);
      if (isLoginWithOtp.value) {
        // OTP mode — only email needed
        return emailError.value.isEmpty && emailController.text.isNotEmpty;
      }
      validatePassword(passwordController.text, isSubmit: true);
      return emailError.value.isEmpty &&
          passwordError.value.isEmpty &&
          emailController.text.isNotEmpty &&
          passwordController.text.isNotEmpty;
    } else {
      validatePhone(phoneController.text, isSubmit: true);
      //validatePassword(passwordController.text);
      return phoneError.value.isEmpty &&
          phoneController.text.isNotEmpty;
    }
  }

  void login(){

    if (validateAll()) {
      TextInput.finishAutofillContext();
      if (isEmail.value) {
        isLoginWithOtp.value ? loginWithEmailOtp() : loginUser();
      } else {
        loginUserWithOtp();
      }
    } else {
      final ctx = Get.context;
      if (ctx != null) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(
            content: Text("Please fix the errors before login"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> loginUser() async {
    if(await AppFunction.isInternetAvailable()){
      try {
        isLoading.value = true;

        final response =await _apiClient.loginUser(
          emailController.text,
          passwordController.text,
          AppConstants.buyerUserType,
          "",
        );


        dynamic body = response.data;
        if (body is String) body = json.decode(body);

        final common = BaseResponse<LoginData>.fromJson(
          body,
          fromJsonT: (data) => LoginData.fromJson(data),
        );

        if(common.responseCode=="200"){
          if(common.status==AppConstants.SUCCESS){
            controllerSocial.saveLoginData(common.data);
            AppAnalyticsService.login();
           // await saveLoginData(common.data);
          }
          // else if (common.status == AppConstants.WARNING && common.notVerified != null) {
          //
          // }
          else{
            // errorMessage.value = common.msg;
            AppDialog.showMessage(common.msg);
          }

        }else{
          // errorMessage.value = common.msg;
          AppDialog.showMessage(common.msg);
        }


      } catch (e) {
        print('❌ Exception in fetchSplashScreenData: $e');
        // errorMessage.value = e.toString();
      } finally {
        isLoading.value = false;
      }
    }

  }

  /// 🔹 Login with Email OTP — sends OTP to the given email
  Future<void> loginWithEmailOtp() async {
    if (await AppFunction.isInternetAvailable()) {
      try {
        isLoading.value = true;

        final response = await _apiClient.getEmailLoginOtp(emailController.text.trim());

        dynamic body = response.data;
        if (body is String) body = json.decode(body);

        final common = BaseResponse<LoginData>.fromJson(
          body,
          fromJsonT: (data) => LoginData.fromJson(data),
        );

        if (common.responseCode == "200") {
          if (common.status == AppConstants.SUCCESS) {
            Get.to(() => ConfirmPhoneOtpView(
              dCode: '',
              phoneNumber: emailController.text.trim(),
              userId: common.data?.userId ?? '',
              isUpdate: false,
              isEmail: true,
            ));
          } else {
            AppDialog.showMessage(common.msg);
          }
        } else if (common.responseCode == "404") {
          final dialogCtx = Get.overlayContext ?? Get.context;
          if (dialogCtx != null) {
            showRegisterDialog(
              dialogCtx,
              "Your email does not exist. Do you want to Register?",
            );
          }
        } else {
          AppDialog.showMessage(common.msg);
        }
      } catch (e) {
        print('❌ Exception in loginWithEmailOtp: $e');
      } finally {
        isLoading.value = false;
      }
    }
  }


  Future<void> loginUserWithOtp() async {
    if(await AppFunction.isInternetAvailable()){
      try {
        isLoading.value = true;
        final response = await _apiClient.loginUserWithOtp(selectedCountryCode.value, phoneController.text, AppConstants.ERROR);

        dynamic body = response.data;
        if (body is String) body = json.decode(body);

        final common = BaseResponse<LoginData>.fromJson(
          body,
          fromJsonT: (data) => LoginData.fromJson(data),
        );

        if(common.responseCode=="200"){

          if(common.status==AppConstants.SUCCESS){

            Get.to(() => ConfirmPhoneOtpView(
              dCode: selectedCountryCode.value ,
              phoneNumber: phoneController.text,
              userId:common.data?.userId??"" ,
              isUpdate: false,
            ));

            // Get.toNamed(AppRoutes.otpVerification,arguments:{
            //   phoneNumber: selectedCountryCode.value+phoneController.text,
            // });
          }
          else{
            // errorMessage.value = common.msg;
            AppDialog.showMessage(common.msg);
          }

        }else if(common.responseCode=="404"){
          // errorMessage.value = common.msg;
          final dialogCtx = Get.overlayContext ?? Get.context;
          if (dialogCtx != null) {
            showRegisterDialog(
              dialogCtx,
              "Your phone does not exist. Do you want to Register ?",
            );
          }

        }else {
          AppDialog.showMessage(common.msg);
        }


      } catch (e) {
        print('❌ Exception in fetchSplashScreenData: $e');
        // errorMessage.value = e.toString();
      } finally {
        isLoading.value = false;
      }
    }

  }



  void showRegisterDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false, // prevents dismiss on tap outside
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          content: Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black87,
            ),
          ),
          actionsAlignment: MainAxisAlignment.end,
          actions: [
            TextButton(
              onPressed: () {
                Get.back();
                // Navigator.of(dialogContext).pop(); // Close dialog
              },
              child: const Text(
                AppStrings.app_cancel,
                style: TextStyle(
                  fontSize: 15,
                  fontFamily: 'Nunito',
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(width: 10),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // Navigate to register screen or perform any action
                Get.toNamed(AppRoutes.signUp);
              },
              child: const Text(
                AppStrings.app_click_here,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black,
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

}