import 'dart:typed_data';

import 'package:fhir_r4/fhir_r4.dart';
import 'package:fhir_questionnaire_r4/fhir_questionnaire_r4.dart';
import 'package:flutter_test/flutter_test.dart';

const _questionnaireJson = '''
{
  "resourceType": "Questionnaire",
  "id": "example-signature",
  "status": "draft",
  "extension": [
    {
      "url": "http://hl7.org/fhir/StructureDefinition/questionnaire-signatureRequired",
      "valueCodeableConcept": {
        "coding": [
          {
            "system": "urn:iso-astm:E1762-95:2013",
            "code": "1.2.840.10065.1.12.1.1",
            "display": "Author's Signature"
          }
        ]
      }
    }
  ],
  "item": [
    { "linkId": "intro", "type": "display", "text": "Intro" },
    {
      "linkId": "consent-group",
      "type": "group",
      "text": "Consent",
      "extension": [
        {
          "url": "http://hl7.org/fhir/StructureDefinition/questionnaire-signatureRequired",
          "valueCodeableConcept": {
            "coding": [
              {
                "system": "urn:iso-astm:E1762-95:2013",
                "code": "1.2.840.10065.1.12.1.7",
                "display": "Consent Signature"
              }
            ]
          }
        }
      ],
      "item": [
        { "linkId": "consent-agree", "type": "boolean", "text": "Agree" }
      ]
    }
  ]
}
''';

List<QuestionnaireItemBundle> _flatten(
  List<QuestionnaireItemBundle> bundles,
) => [
  for (final bundle in bundles) ...[bundle, ..._flatten(bundle.children ?? [])],
];

void main() {
  final fakePng = Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    1,
    2,
    3,
    4,
  ]);

  test(
    'parsed Questionnaire.id is a FhirId and Extension.url is a FhirUri',
    () {
      final questionnaire = Questionnaire.fromJsonString(_questionnaireJson);

      expect(questionnaire.id, isA<FhirId>());
      expect(questionnaire.id?.valueString, 'example-signature');
      expect(questionnaire.extension_, isNotEmpty);
      expect(questionnaire.extension_!.first.url, isA<FhirUri>());
      expect(
        questionnaire.extension_!.first.url.valueString,
        FhirConstants.signatureRequiredExtensionUrl,
      );
    },
  );

  test('signature extensions are emitted with a FhirUri url', () {
    final ext = QuestionnaireController().buildSignatureExtension(fakePng);

    expect(ext.url, isA<FhirUri>());
    expect(ext.url, isNot(isA<FhirString>()));
    expect(ext.url.valueString, FhirConstants.responseSignatureExtensionUrl);
  });

  test(
    'generated QuestionnaireResponse keeps signature urls as FhirUri',
    () async {
      final questionnaire = Questionnaire.fromJsonString(_questionnaireJson);
      final controller = QuestionnaireController();
      final bundles = controller.buildQuestionnaireItems(questionnaire);
      final signatureBundles = _flatten(bundles)
          .where((bundle) => bundle.signatureController != null)
          .toList();
      expect(signatureBundles, isNotEmpty);
      signatureBundles.first.signatureController!.value = fakePng;

      final response = await controller.generateResponse(
        questionnaire: questionnaire,
        itemBundles: bundles,
      );
      final groupResponse = response.item!.firstWhere(
        (item) => item.linkId == FhirString('consent-group'),
      );

      expect(groupResponse.extension_, isNotEmpty);
      expect(groupResponse.extension_!.first.url, isA<FhirUri>());
      expect(
        groupResponse.extension_!.first.url.valueString,
        FhirConstants.responseSignatureExtensionUrl,
      );
    },
  );
}
