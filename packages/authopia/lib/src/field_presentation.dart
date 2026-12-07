import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';

/// How a text-like field is presented: keyboard, autofill, obscuring.
typedef TextPresentation = ({
  TextInputType keyboardType,
  List<String> autofillHints,
  bool obscureText,
  TextCapitalization textCapitalization,
});

/// The presentation of [field], or `null` if it is not a text input.
TextPresentation? textPresentation(FieldSpec field) => switch (field) {
  IdentifierFieldSpec(:final identifier) => switch (identifier) {
    EmailIdentifierSpec() => _plain(TextInputType.emailAddress, [
      AutofillHints.email,
    ]),
    PhoneIdentifierSpec() => _plain(TextInputType.phone, [
      AutofillHints.telephoneNumber,
    ]),
    EmailOrPhoneIdentifierSpec() => _plain(TextInputType.emailAddress, [
      AutofillHints.username,
    ]),
  },
  PasswordFieldSpec(:final isNew) => (
    keyboardType: TextInputType.visiblePassword,
    autofillHints: [
      if (isNew) AutofillHints.newPassword else AutofillHints.password,
    ],
    obscureText: true,
    textCapitalization: TextCapitalization.none,
  ),
  ConfirmPasswordFieldSpec() => (
    keyboardType: TextInputType.visiblePassword,
    autofillHints: const [AutofillHints.newPassword],
    obscureText: true,
    textCapitalization: TextCapitalization.none,
  ),
  TextFieldSpec(:final purpose) => switch (purpose) {
    TextPurpose.plain => _plain(TextInputType.text, const []),
    TextPurpose.givenName => _name([AutofillHints.givenName]),
    TextPurpose.familyName => _name([AutofillHints.familyName]),
    TextPurpose.fullName => _name([AutofillHints.name]),
    TextPurpose.email => _plain(TextInputType.emailAddress, [
      AutofillHints.email,
    ]),
    TextPurpose.phone => _plain(TextInputType.phone, [
      AutofillHints.telephoneNumber,
    ]),
    TextPurpose.streetAddress => _plain(TextInputType.streetAddress, [
      AutofillHints.streetAddressLine1,
    ]),
    TextPurpose.city => (
      keyboardType: TextInputType.text,
      autofillHints: const [AutofillHints.addressCity],
      obscureText: false,
      textCapitalization: TextCapitalization.words,
    ),
    TextPurpose.postalCode => _plain(TextInputType.text, [
      AutofillHints.postalCode,
    ]),
    TextPurpose.number => _plain(TextInputType.number, const []),
  },
  CheckboxFieldSpec() || DateFieldSpec() || ChoiceFieldSpec() => null,
};

TextPresentation _plain(TextInputType keyboard, List<String> hints) => (
  keyboardType: keyboard,
  autofillHints: hints,
  obscureText: false,
  textCapitalization: TextCapitalization.none,
);

TextPresentation _name(List<String> hints) => (
  keyboardType: TextInputType.name,
  autofillHints: hints,
  obscureText: false,
  textCapitalization: TextCapitalization.words,
);
