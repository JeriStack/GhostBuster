// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Cebuano (`ceb`).
class AppLocalizationsCeb extends AppLocalizations {
  AppLocalizationsCeb([String locale = 'ceb']) : super(locale);

  @override
  String get appTitle => 'GhostBuster - Tago nga Pag-ikyas';

  @override
  String get appSubtitle => 'Tighimo og Pekeng Tawag';

  @override
  String get escapeSequenceArmed => 'Andam na ang Pag-ikyas';

  @override
  String incomingCallTriggersIn(int seconds) {
    return 'Motingog ang tawag sulod sa $seconds ka segundo...';
  }

  @override
  String get configureTriggerDesc =>
      'I-set ang oras sa paghulat ug pilia ang pekeng persona.';

  @override
  String get callerPersona => 'PERSONA SA MANANAWAG';

  @override
  String get triggerDelay => 'ORAS SA PAGHULAT';

  @override
  String armEscapeCall(int seconds) {
    return 'ANDAMA ANG TAWAG (${seconds}s HULAT)';
  }

  @override
  String cancelCountdown(int seconds) {
    return 'IKANSELA ANG ORAS (${seconds}s)';
  }

  @override
  String get simulationDisclaimer =>
      'Pangsundog lamang. Walay aktwal nga linya sa telepono o network nga gigamit.';

  @override
  String get mobile => 'mobile';

  @override
  String get remindMe => 'Pahinumdomi Ko';

  @override
  String get message => 'Mensahe';

  @override
  String get slideToAnswer => 'i-slide aron tubagon';

  @override
  String get decline => 'Balibari';

  @override
  String get mute => 'i-mute';

  @override
  String get unmute => 'i-unmute';

  @override
  String get keypad => 'Keypad';

  @override
  String get hideKeypad => 'Itago ang Keypad';

  @override
  String get speaker => 'Speaker';

  @override
  String get addCall => 'dugang tawag';

  @override
  String get facetime => 'FaceTime';

  @override
  String get contacts => 'mga kontak';

  @override
  String get endCall => 'Undanga ang Tawag';

  @override
  String get language => 'Pinulongan';

  @override
  String get selectLanguage => 'Pilia ang Pinulongan';

  @override
  String get english => 'Iningles';

  @override
  String get tagalog => 'Tagalog';

  @override
  String get cebuano => 'Cebuano / Bisaya';

  @override
  String get errorAudioUnavailable =>
      'Dili magamit ang audio track. Luwas nga magpadayon nga walay tingog.';

  @override
  String get personaMom => 'Mama';

  @override
  String get personaLandlord => 'Tag-iya sa Balay (Maintenance)';

  @override
  String get personaOffice => 'Opisina / Dispatch';

  @override
  String get setupTagline => 'DISKRETONG PAGBIYA. MAS NINDOT NGA ADLAW.';

  @override
  String get setupFieldMode => 'MODE SA DAPIT';

  @override
  String get setupTitle => 'Andama imong paggawas';

  @override
  String get setupSubtitle => 'Matuohon nga tawag, sa saktong oras.';

  @override
  String get setupRingDelay => 'DELAY SA TAWAG';

  @override
  String get setupRingDelayHelp => 'Itakda kon kanus-a mosulod ang tawag.';

  @override
  String get setupDelay10Seconds => '10 seg';

  @override
  String get setupDelay30Seconds => '30 seg';

  @override
  String get setupDelay1Minute => '1 min';

  @override
  String get setupDelay3Minutes => '3 min';

  @override
  String get ringtoneTelephone => 'Telepono';

  @override
  String get ringtoneRinging => 'Klasikong Tingog';

  @override
  String get ringtoneClassic => 'Klasikong Telepono';

  @override
  String get ringtoneModern1 => 'Moderno 1';

  @override
  String get ringtoneModern2 => 'Moderno 2';

  @override
  String get setupDelayCustom => 'Pinasahi';

  @override
  String get setupDelayCustomTitle => 'Pinasahi nga delay sa tawag';

  @override
  String get setupDelayCustomRange => 'Tali sa 10 segundo ug 3 minuto.';

  @override
  String get setupDelaySet => 'I-SET';

  @override
  String get setupIncomingCall => 'MOSULOD NGA TAWAG';

  @override
  String get setupNoCallerSelected => 'Walay napiling kontak';

  @override
  String get setupNoCallerHint =>
      'Pagdugang og custom nga caller aron makasugod.';

  @override
  String get setupNoCallersAvailable => 'Wala pa kay nadugang nga caller.';

  @override
  String get setupCallerRequired =>
      'Pagdugang og caller sa dili pa magsugod og simulated nga tawag.';

  @override
  String get setupPreview => 'TAN-AWA';

  @override
  String get setupEmergencyContact => 'Kontak sa emerhensya';

  @override
  String get setupVoicePanicked => 'TINGOG: NATARANTA';

  @override
  String get setupRingtone => 'Tingog sa Tawag';

  @override
  String get setupRingtoneContainment => 'Alarmang Pang-alerto';

  @override
  String get setupRingtoneSoft => 'Hinay nga Chime';

  @override
  String get setupRingtoneClassic => 'Klasikong Ringtone';

  @override
  String get setupScriptLanguage => 'PINULONGAN SA SCRIPT';

  @override
  String get setupSituationEvent => 'SITWASYON / HITABO';

  @override
  String get setupSituationHint =>
      'pananglitan, Naa ko sa party ug andam nang mouli';

  @override
  String get setupVoiceScript => 'SCRIPT SA TINGOG';

  @override
  String get setupGenerateWithAI => 'Himoa gamit ang AI';

  @override
  String get setupWriteMyOwn => 'Ako ang mosulat';

  @override
  String get setupScriptHint => 'Isulat ang imong script...';

  @override
  String get setupScriptExample =>
      'Uy, matawagan ko nimo? Kinahanglan kog rason para makagawas.';

  @override
  String get setupReviewNote => 'Susiha ug usba una gamiton.';

  @override
  String get setupArmButton => 'ANDAMA ANG TAGO NGA MODE';

  @override
  String get setupArmedStatus => 'ANDAM NA ANG TAGO NGA MODE';

  @override
  String get setupDisclaimer =>
      'Peke nga tawag ra. Walay gi-dial ug walay network sa telepono nga gigamit. Ablihi lang ang app hangtod motingog ang tawag.';

  @override
  String get countdownStandingBy => 'Naghulat...';

  @override
  String get countdownSilent => 'TAGO NGA PAG-IHAP';

  @override
  String get countdownCancelButton => 'IKANSELA';

  @override
  String get incomingCallTitle => 'Mosulod nga tawag...';

  @override
  String get tapToAnswer => 'PINDOTA ARON TUBAGON';

  @override
  String get callConnected => 'Konektado';

  @override
  String get activeCallScript => 'Script';

  @override
  String get callEndedTitle => 'Nahuman ang tawag';

  @override
  String get callEndedSubtitle => 'Nahuman na ang imong tawag.';

  @override
  String get callEndedReturnButton => 'BALIK SA SETUP';

  @override
  String get callEndedReady => 'Andam na para sa laing tawag.';

  @override
  String get errorInvalidDelay =>
      'Sayop nga delay. Kinahanglan anaa sa taliwala sa 10 ug 180 ka segundo.';

  @override
  String get errorSimulationActive =>
      'Naay aktibong tawag. Palihug hulat o ikansela ang kasamtangang tawag.';

  @override
  String get languageSystem => 'Pinulongan sa device';

  @override
  String get setupChooseCaller => 'Pilia ang motawag';

  @override
  String get personaRelationshipLandlord => 'Tigdumala sa paabangan';

  @override
  String get personaRelationshipOffice => 'Suporta sa trabaho';

  @override
  String get personaVoiceUrgent => 'TINGOG: DINALIAN';

  @override
  String get personaVoiceNone => 'SCRIPT RA';

  @override
  String get setupAudioMissingRingtone =>
      'Walay na-install nga ringtone. Mogawas ang tawag apan dili kini motingog og kusog.';

  @override
  String get setupAudioMissingVoice =>
      'Wala pay napiling voice recording. Pag-record og mubo nga clip aron naa kay madungog nga tinuod nga tingog inig tubag nimo.';

  @override
  String get countdownKeepOpen =>
      'Ablihi lang ang GhostBuster. Ma-kansela ang tawag kung mobiya ka sa app.';

  @override
  String get countdownRingNow => 'Ipakita na ang umaabot nga tawag';

  @override
  String get activeCallScriptTitle => 'EMERGENCY NGA SCRIPT';

  @override
  String get voiceManagerTitle => 'Tigdumala sa Voice Script';

  @override
  String get voiceManagerEntry => 'Mga voice script';

  @override
  String get voiceCreateRecording => 'Paghimo og Recording';

  @override
  String get voiceEmptyTitle => 'Wala pay voice script';

  @override
  String get voiceEmptyBody =>
      'Pagrecord sa imong kaugalingong emergency voice script nga motugtog sa simulated nga tawag.';

  @override
  String get voiceRecordingNow => 'Nagrecord...';

  @override
  String get voicePaused => 'Naka-pause';

  @override
  String get voicePause => 'I-pause';

  @override
  String get voiceResume => 'Padayon';

  @override
  String get voiceStop => 'Hunong';

  @override
  String get voiceCancel => 'Kanselahon';

  @override
  String get voiceReviewTitle => 'Nakuha ang recording';

  @override
  String get voicePreview => 'I-preview';

  @override
  String get voiceStopPreview => 'Hunongon ang preview';

  @override
  String get voiceRetake => 'Usba';

  @override
  String get voiceSave => 'I-save';

  @override
  String get voiceSaveTitle => 'I-save ang recording';

  @override
  String get voiceRename => 'Usba ang ngalan';

  @override
  String get voiceRenameTitle => 'Usba ang ngalan';

  @override
  String get voiceDelete => 'Papason';

  @override
  String get voiceDeleteTitle => 'Papason ang recording?';

  @override
  String get voiceDeleteBody =>
      'Permanente nga tangtangon niini ang recording gikan niini nga device.';

  @override
  String get voiceNameLabel => 'Ngalan sa senaryo';

  @override
  String get voiceDescriptionLabel => 'Paghulagway (opsyonal)';

  @override
  String get voiceUseForCall => 'Gamita sa tawag';

  @override
  String get voiceSelectedForCall => 'Napili para sa tawag';

  @override
  String get voiceSavedSuccess => 'Na-save ang voice script.';

  @override
  String get voiceDeletedSuccess => 'Napapas ang recording.';

  @override
  String get voiceMicDenied =>
      'Kinahanglan ang pagtugot sa mikropono aron makarecord.';

  @override
  String get voiceMicDeniedForever =>
      'Na-block ang mikropono. I-enable kini sa system settings.';

  @override
  String get voiceRecordFailed => 'Napakyas ang pagrecord. Sulayi pag-usab.';

  @override
  String get voiceSaveFailed => 'Dili ma-save ang recording.';

  @override
  String get voiceEmptyRecording => 'Nawala o walay sulod ang recording file.';

  @override
  String get voiceRecordBlocked =>
      'Humana una ang kasamtangang tawag sa dili pa magrecord.';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Setting sa device';

  @override
  String get themeLight => 'Hayag';

  @override
  String get themeDark => 'Ngitngit';

  @override
  String get setupPreviewRingtone => 'Paminawa ang ringtone';

  @override
  String get setupStopRingtonePreview => 'Hunonga ang preview sa ringtone';

  @override
  String get setupRecordVoiceCta => 'Pag-record og voice script';

  @override
  String get setupStealthBlackout => 'Tago nga Blackout';

  @override
  String get stealthBlackoutHint =>
      'I-double tap aron andamon · Pindota og dugay aron mogawas';

  @override
  String get stealthBlackoutArmedHint =>
      'Andam na · Pindota og dugay aron ikansela';

  @override
  String get stealthBlackoutArmAction => 'Andama ang pekeng tawag';

  @override
  String get stealthBlackoutExitAction => 'Gawas sa tago nga mode';

  @override
  String get setupRingingTimeoutLabel => 'Oras sa pagtingog';

  @override
  String get setupRingingTimeoutOff => 'Dili gyud';

  @override
  String get setupAutoEndVoiceLabel =>
      'Awtomatikong undangon kon mahuman ang tingog';

  @override
  String get callerAddNew => 'Pagdugang og pinasahing motawag';

  @override
  String get callerCreateTitle => 'Bag-ong pinasahing motawag';

  @override
  String get callerEditTitle => 'Usba ang motawag';

  @override
  String get callerNameLabel => 'Ngalan sa motawag';

  @override
  String get callerNameHint => 'pan. Ate Grace';

  @override
  String get callerNumberLabel => 'Numero sa telepono';

  @override
  String get callerNumberHint => 'pan. 09534672896';

  @override
  String get callerNumberInvalid =>
      'Ibutang ang eksaktong 11 ka digit (pan. 09534672896).';

  @override
  String get callerPhotoTitle => 'Litrato sa motawag';

  @override
  String get callerPhotoSubtitle => 'Pagdugang og litrato gikan sa gallery';

  @override
  String get callerPhotoAddAction => 'Pagdugang og litrato';

  @override
  String get callerPhotoChangeAction => 'Ilisan';

  @override
  String get callerPhotoRemoveAction => 'Tangtanga';

  @override
  String get callerPhotoPickFailed =>
      'Dili maablihan ang mga litrato. Sulayi pag-usab.';

  @override
  String get callerPhotoSaveFailed =>
      'Dili ma-save ang napiling litrato. Sulayi pag-usab.';

  @override
  String get callerRelationshipLabel => 'Relasyon (opsyonal)';

  @override
  String get callerRelationshipHint => 'pan. Pamilya, Trabaho, Silingan';

  @override
  String get callerSaveAction => 'I-save ang motawag';

  @override
  String get callerDeleteAction => 'Papason';

  @override
  String get callerDeleteConfirmTitle => 'Papason ang pinasahing motawag?';

  @override
  String callerDeleteConfirmBody(String name) {
    return 'Tangtangon si $name gikan sa imong naka-save nga mga motawag?';
  }

  @override
  String get callerNameRequired => 'Isulat ang ngalan sa motawag';

  @override
  String get callerCustomBadge => 'Pinasahi';

  @override
  String get callerComedyBadge => 'Cebu Easter Egg';

  @override
  String get setupCallSkinLabel => 'Estilo sa screen sa tawag';

  @override
  String get callSkinGhostBuster => 'GhostBuster';

  @override
  String get callSkinAndroid => 'Android';

  @override
  String get callSkinIos => 'iOS';

  @override
  String get easterEggUnlockedToast => 'Na-unlock na ang Cebu Easter Egg Pack!';

  @override
  String get easterEggPackTitle => 'Cebu Comedy Pack';

  @override
  String get easterEggPackSubtitle =>
      'Mga bonus nga motawag ug script sa Hacktoberfest Cebu 2026';

  @override
  String get semanticsDeclineCall => 'Balibari ang tawag';

  @override
  String get semanticsAnswerCall => 'Tubaga ang tawag';

  @override
  String get semanticsEndCall => 'Undanga ang tawag';

  @override
  String get semanticsToggleMute => 'I-toggle ang mute';

  @override
  String get semanticsToggleKeypad => 'I-toggle ang keypad';

  @override
  String get semanticsToggleSpeaker => 'I-toggle ang speaker';

  @override
  String get semanticsToggleScript => 'I-toggle ang emergency nga script';

  @override
  String get semanticsHideKeypad => 'Itago ang keypad';

  @override
  String semanticsDialDigit(String digit) {
    return 'I-dial ang $digit';
  }

  @override
  String get semanticsProximityScreenDimmed =>
      'Ngitngit ang screen samtang duol ang telepono sa imong dunggan';

  @override
  String get countdownBannerBrand => 'PHANTOM EXIT';

  @override
  String get countdownBannerStealth => 'AKTIBO ANG STEALTH';

  @override
  String get customCallerSaveFailed =>
      'Dili ma-save ang manawag. Palihug sulayi pag-usab.';

  @override
  String get unitSecondsShort => 'seg';

  @override
  String get unitMinutesShort => 'min';

  @override
  String get voiceOpenSettings => 'Ablihi ang Settings';

  @override
  String get voiceNameRequired =>
      'Palihug isulat ang ngalan niini nga recording.';

  @override
  String get setupClearRecordedVoice => 'Tangtanga';

  @override
  String get easterEggRelMarites => 'Balita sa Silong';

  @override
  String get easterEggRelLechon => 'Prayoridad sa Sugbo';

  @override
  String get easterEggRelTraffic => 'Trapiko sa Banilad';

  @override
  String get answer => 'Tubaga';

  @override
  String get activeCallMutedStatus => 'Naka-mute';
}
