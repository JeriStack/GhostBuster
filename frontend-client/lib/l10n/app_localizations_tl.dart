// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tagalog (`tl`).
class AppLocalizationsTl extends AppLocalizations {
  AppLocalizationsTl([String locale = 'tl']) : super(locale);

  @override
  String get appTitle => 'GhostBuster - Palihim na Pagtakas';

  @override
  String get appSubtitle => 'Tagabuo ng Huwad na Tawag';

  @override
  String get escapeSequenceArmed => 'Nakahanda na ang Pagtakas';

  @override
  String incomingCallTriggersIn(int seconds) {
    return 'Tutunog ang tawag sa loob ng $seconds segundo...';
  }

  @override
  String get configureTriggerDesc =>
      'Itakda ang oras ng paghihintay at piliin ang huwad na personahe.';

  @override
  String get callerPersona => 'PERSONAHE NG TUMATAWAG';

  @override
  String get triggerDelay => 'ORAS NG PAGHIHINTAY';

  @override
  String armEscapeCall(int seconds) {
    return 'IHANDA ANG TAWAG (${seconds}s PAGHINTAY)';
  }

  @override
  String cancelCountdown(int seconds) {
    return 'IKANSELA ANG ORAS (${seconds}s)';
  }

  @override
  String get simulationDisclaimer =>
      'Panggagaya lamang. Walang aktwal na linya ng telepono o network ang ginagamit.';

  @override
  String get mobile => 'mobile';

  @override
  String get remindMe => 'Ipaalala sa Akin';

  @override
  String get message => 'Mensahe';

  @override
  String get slideToAnswer => 'i-slide upang sagutin';

  @override
  String get decline => 'Tanggihan';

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
  String get addCall => 'dagdag tawag';

  @override
  String get facetime => 'FaceTime';

  @override
  String get contacts => 'mga kontak';

  @override
  String get endCall => 'Tapusin ang Tawag';

  @override
  String get language => 'Wika';

  @override
  String get selectLanguage => 'Pumili ng Wika';

  @override
  String get english => 'Ingles';

  @override
  String get tagalog => 'Tagalog';

  @override
  String get cebuano => 'Cebuano / Bisaya';

  @override
  String get errorAudioUnavailable =>
      'Hindi magagamit ang audio track. Ligtas na ipinagpapatuloy nang walang tunog.';

  @override
  String get personaMom => 'Nanay';

  @override
  String get personaLandlord => 'May-ari ng Bahay (Maintenance)';

  @override
  String get personaOffice => 'Opisina / Dispatch';

  @override
  String get setupTagline => 'DISKRETONG PAG-ALIS. MAS MAGANDANG ARAW.';

  @override
  String get setupFieldMode => 'MODE SA LUGAR';

  @override
  String get setupTitle => 'Ihanda ang pag-alis mo';

  @override
  String get setupSubtitle => 'Kapani-paniwalang tawag, sa tamang oras.';

  @override
  String get setupRingDelay => 'ANTALA BAGO TUMAWAG';

  @override
  String get setupRingDelayHelp => 'Itakda kung kailan papasok ang tawag.';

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
  String get ringtoneRinging => 'Klasikong Tunog';

  @override
  String get ringtoneClassic => 'Klasikong Telepono';

  @override
  String get ringtoneModern1 => 'Moderno 1';

  @override
  String get ringtoneModern2 => 'Moderno 2';

  @override
  String get setupDelayCustom => 'Pasadya';

  @override
  String get setupDelayCustomTitle => 'Pasadyang antala ng tawag';

  @override
  String get setupDelayCustomRange => 'Sa pagitan ng 10 segundo at 3 minuto.';

  @override
  String get setupDelaySet => 'ITAKDA';

  @override
  String get setupIncomingCall => 'PAPASOK NA TAWAG';

  @override
  String get setupNoCallerSelected => 'Walang napiling contact';

  @override
  String get setupNoCallerHint =>
      'Magdagdag ng custom na caller para makapagsimula.';

  @override
  String get setupNoCallersAvailable => 'Wala ka pang naidaragdag na caller.';

  @override
  String get setupCallerRequired =>
      'Magdagdag ng caller bago magsimula ng simulated na tawag.';

  @override
  String get setupPreview => 'SILIPIN';

  @override
  String get setupEmergencyContact => 'Pang-emergency na contact';

  @override
  String get setupVoicePanicked => 'BOSES: TARANTA';

  @override
  String get setupRingtone => 'Tono ng Tawag';

  @override
  String get setupRingtoneContainment => 'Alarmang Pang-alerto';

  @override
  String get setupRingtoneSoft => 'Mahinang Tunog';

  @override
  String get setupRingtoneClassic => 'Klasikong Ringtone';

  @override
  String get setupScriptLanguage => 'WIKA NG SCRIPT';

  @override
  String get setupSituationEvent => 'SITWASYON / PANGYAYARI';

  @override
  String get setupSituationHint => 'hal., Nasa party ako at handa nang umuwi';

  @override
  String get setupVoiceScript => 'SCRIPT NG SASABIHIN';

  @override
  String get setupGenerateWithAI => 'Gumawa gamit ang AI';

  @override
  String get setupWriteMyOwn => 'Ako ang susulat';

  @override
  String get setupScriptHint => 'Isulat ang script mo...';

  @override
  String get setupScriptExample =>
      'Uy, puwede mo ba akong tawagan? Kailangan ko ng dahilan para makalabas.';

  @override
  String get setupReviewNote => 'Suriin at i-edit bago gamitin.';

  @override
  String get setupArmButton => 'IHANDA ANG PALIHIM NA MODE';

  @override
  String get setupArmedStatus => 'NAIHANDA NA ANG PALIHIM NA MODE';

  @override
  String get setupDisclaimer =>
      'Huwad na tawag lamang. Walang dina-dial at walang network ng telepono na ginagamit. Panatilihing bukas ang app hanggang tumunog ang tawag.';

  @override
  String get countdownStandingBy => 'Nakaantabay...';

  @override
  String get countdownSilent => 'PALIHIM NA PAGBILANG';

  @override
  String get countdownCancelButton => 'IKANSELA';

  @override
  String get incomingCallTitle => 'Papasok na tawag...';

  @override
  String get tapToAnswer => 'PINDUTIN UPANG SAGUTIN';

  @override
  String get callConnected => 'Konektado';

  @override
  String get activeCallScript => 'Script';

  @override
  String get callEndedTitle => 'Tapos na ang tawag';

  @override
  String get callEndedSubtitle => 'Natapos na ang iyong tawag.';

  @override
  String get callEndedReturnButton => 'BUMALIK SA SETUP';

  @override
  String get callEndedReady => 'Handa na para sa isa pang tawag.';

  @override
  String get errorInvalidDelay =>
      'Maling oras ng paghihintay. Dapat ay nasa pagitan ng 10 at 180 segundo.';

  @override
  String get errorSimulationActive =>
      'May aktibong tawag na. Maghintay o ikansela ang kasalukuyang tawag.';

  @override
  String get languageSystem => 'Wika ng device';

  @override
  String get setupChooseCaller => 'Pumili ng tatawag';

  @override
  String get personaRelationshipLandlord => 'Tagapamahala ng paupahan';

  @override
  String get personaRelationshipOffice => 'Suporta sa trabaho';

  @override
  String get personaVoiceUrgent => 'BOSES: MADALIAN';

  @override
  String get personaVoiceNone => 'SCRIPT LANG';

  @override
  String get setupAudioMissingRingtone =>
      'Walang naka-install na ringtone. Lalabas ang tawag pero hindi ito tutunog nang malakas.';

  @override
  String get setupAudioMissingVoice =>
      'Wala pang napiling voice recording. Mag-record ng maikling clip para may maririnig kang totoong boses pagkasagot mo.';

  @override
  String get countdownKeepOpen =>
      'Panatilihing bukas ang GhostBuster. Makakansela ang tawag kapag umalis ka sa app.';

  @override
  String get countdownRingNow => 'Ipakita na ang papasok na tawag';

  @override
  String get activeCallScriptTitle => 'EMERGENCY NA SCRIPT';

  @override
  String get voiceManagerTitle => 'Tagapamahala ng Voice Script';

  @override
  String get voiceManagerEntry => 'Mga voice script';

  @override
  String get voiceCreateRecording => 'Gumawa ng Recording';

  @override
  String get voiceEmptyTitle => 'Wala pang voice script';

  @override
  String get voiceEmptyBody =>
      'Mag-record ng sarili mong emergency voice script na tutugtog sa simulated na tawag.';

  @override
  String get voiceRecordingNow => 'Nagre-record...';

  @override
  String get voicePaused => 'Naka-pause';

  @override
  String get voicePause => 'I-pause';

  @override
  String get voiceResume => 'Ituloy';

  @override
  String get voiceStop => 'Itigil';

  @override
  String get voiceCancel => 'Kanselahin';

  @override
  String get voiceReviewTitle => 'Nakuha ang recording';

  @override
  String get voicePreview => 'I-preview';

  @override
  String get voiceStopPreview => 'Itigil ang preview';

  @override
  String get voiceRetake => 'Ulitin';

  @override
  String get voiceSave => 'I-save';

  @override
  String get voiceSaveTitle => 'I-save ang recording';

  @override
  String get voiceRename => 'Palitan ng pangalan';

  @override
  String get voiceRenameTitle => 'Palitan ng pangalan';

  @override
  String get voiceDelete => 'Burahin';

  @override
  String get voiceDeleteTitle => 'Burahin ang recording?';

  @override
  String get voiceDeleteBody =>
      'Permanenteng aalisin nito ang recording sa device na ito.';

  @override
  String get voiceNameLabel => 'Pangalan ng senaryo';

  @override
  String get voiceDescriptionLabel => 'Paglalarawan (opsyonal)';

  @override
  String get voiceUseForCall => 'Gamitin sa tawag';

  @override
  String get voiceSelectedForCall => 'Napili para sa tawag';

  @override
  String get voiceSavedSuccess => 'Na-save ang voice script.';

  @override
  String get voiceDeletedSuccess => 'Nabura ang recording.';

  @override
  String get voiceMicDenied =>
      'Kailangan ng pahintulot sa mikropono para makapag-record.';

  @override
  String get voiceMicDeniedForever =>
      'Naka-block ang mikropono. I-enable ito sa system settings.';

  @override
  String get voiceRecordFailed => 'Nabigo ang pag-record. Subukan ulit.';

  @override
  String get voiceSaveFailed => 'Hindi ma-save ang recording.';

  @override
  String get voiceEmptyRecording =>
      'Nawawala o walang laman ang recording file.';

  @override
  String get voiceRecordBlocked =>
      'Tapusin muna ang kasalukuyang tawag bago mag-record.';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Setting ng device';

  @override
  String get themeLight => 'Maliwanag';

  @override
  String get themeDark => 'Madilim';

  @override
  String get setupPreviewRingtone => 'Pakinggan ang ringtone';

  @override
  String get setupStopRingtonePreview => 'Itigil ang preview ng ringtone';

  @override
  String get setupRecordVoiceCta => 'Mag-record ng voice script';

  @override
  String get setupStealthBlackout => 'Palihim na Blackout';

  @override
  String get stealthBlackoutHint =>
      'I-double tap para ihanda · Pindutin nang matagal para lumabas';

  @override
  String get stealthBlackoutArmedHint =>
      'Nakahanda · Pindutin nang matagal para ikansela';

  @override
  String get stealthBlackoutArmAction => 'Ihanda ang huwad na tawag';

  @override
  String get stealthBlackoutExitAction => 'Lumabas sa palihim na mode';

  @override
  String get setupRingingTimeoutLabel => 'Oras ng pagtunog';

  @override
  String get setupRingingTimeoutOff => 'Hindi kailanman';

  @override
  String get setupAutoEndVoiceLabel => 'Kusang ibaba kapag natapos ang boses';

  @override
  String get callerAddNew => 'Magdagdag ng pasadyang tatawag';

  @override
  String get callerCreateTitle => 'Bagong pasadyang tatawag';

  @override
  String get callerEditTitle => 'I-edit ang tatawag';

  @override
  String get callerNameLabel => 'Pangalan ng tatawag';

  @override
  String get callerNameHint => 'hal. Ate Grace';

  @override
  String get callerNumberLabel => 'Numero ng telepono';

  @override
  String get callerNumberHint => 'hal. 09534672896';

  @override
  String get callerNumberInvalid =>
      'Maglagay ng eksaktong 11 digit (hal. 09534672896).';

  @override
  String get callerPhotoTitle => 'Larawan ng tatawag';

  @override
  String get callerPhotoSubtitle => 'Magdagdag ng larawan mula sa gallery';

  @override
  String get callerPhotoAddAction => 'Magdagdag ng larawan';

  @override
  String get callerPhotoChangeAction => 'Palitan';

  @override
  String get callerPhotoRemoveAction => 'Alisin';

  @override
  String get callerPhotoPickFailed =>
      'Hindi mabuksan ang mga larawan. Subukan muli.';

  @override
  String get callerPhotoSaveFailed =>
      'Hindi ma-save ang napiling larawan. Subukan muli.';

  @override
  String get callerRelationshipLabel => 'Relasyon (opsyonal)';

  @override
  String get callerRelationshipHint => 'hal. Pamilya, Trabaho, Kapitbahay';

  @override
  String get callerSaveAction => 'I-save ang tatawag';

  @override
  String get callerDeleteAction => 'Burahin';

  @override
  String get callerDeleteConfirmTitle => 'Burahin ang pasadyang tatawag?';

  @override
  String callerDeleteConfirmBody(String name) {
    return 'Alisin si $name sa mga naka-save mong tatawag?';
  }

  @override
  String get callerNameRequired => 'Ilagay ang pangalan ng tatawag';

  @override
  String get callerCustomBadge => 'Pasadya';

  @override
  String get callerComedyBadge => 'Cebu Easter Egg';

  @override
  String get setupCallSkinLabel => 'Istilo ng screen ng tawag';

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
      'Mga bonus na tatawag at script ng Hacktoberfest Cebu 2026';

  @override
  String get semanticsDeclineCall => 'Tanggihan ang tawag';

  @override
  String get semanticsAnswerCall => 'Sagutin ang tawag';

  @override
  String get semanticsEndCall => 'Tapusin ang tawag';

  @override
  String get semanticsToggleMute => 'I-toggle ang mute';

  @override
  String get semanticsToggleKeypad => 'I-toggle ang keypad';

  @override
  String get semanticsToggleSpeaker => 'I-toggle ang speaker';

  @override
  String get semanticsToggleScript => 'I-toggle ang emergency na script';

  @override
  String get semanticsHideKeypad => 'Itago ang keypad';

  @override
  String semanticsDialDigit(String digit) {
    return 'I-dial ang $digit';
  }

  @override
  String get semanticsProximityScreenDimmed =>
      'Madilim ang screen habang nakalapit ang telepono sa iyong tainga';

  @override
  String get countdownBannerBrand => 'PHANTOM EXIT';

  @override
  String get countdownBannerStealth => 'AKTIBO ANG STEALTH';

  @override
  String get customCallerSaveFailed =>
      'Hindi ma-save ang tumatawag. Pakisubukang muli.';

  @override
  String get unitSecondsShort => 'seg';

  @override
  String get unitMinutesShort => 'min';

  @override
  String get voiceOpenSettings => 'Buksan ang Settings';

  @override
  String get voiceNameRequired =>
      'Maglagay ng pangalan para sa recording na ito.';

  @override
  String get setupClearRecordedVoice => 'Alisin';

  @override
  String get easterEggRelMarites => 'Balitang Barangay';

  @override
  String get easterEggRelLechon => 'Prayoridad sa Cebu';

  @override
  String get easterEggRelTraffic => 'Trapiko sa Banilad';

  @override
  String get answer => 'Sagutin';

  @override
  String get activeCallMutedStatus => 'Naka-mute';
}
