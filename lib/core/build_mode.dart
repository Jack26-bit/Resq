import 'package:flutter/foundation.dart';

const pilotProject = String.fromEnvironment('RESQ_PILOT_PROJECT');
const pilotBuild =
    pilotProject != '' && !bool.fromEnvironment('RESQ_LOCAL_PREVIEW');
const pilotEchoEnabled = bool.fromEnvironment('RESQ_PILOT_ECHO');

bool get androidDevice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
