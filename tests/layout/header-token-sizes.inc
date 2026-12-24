% Shared assertions for #139's identity-block layout fixtures.
%
% Each wrapper selects one supported body size and decides whether `headline`
% is present. The test records which calibrated size commands the rendered
% header actually calls; checking the token values alone would not catch a
% component that continued to use LaTeX's \Huge/\large/\small defaults.
\ExplSyntaxOn
\bool_new:N \g__cdossier_test_name_size_bool
\bool_new:N \g__cdossier_test_headline_size_bool
\bool_new:N \g__cdossier_test_small_size_bool
\cs_new_eq:NN \__cdossier_test_original_name_size: \CDossierSizeName
\cs_new_eq:NN \__cdossier_test_original_headline_size: \CDossierSizeHeadline
\cs_new_eq:NN \__cdossier_test_original_small_size: \CDossierSizeSmall
\cs_set_protected:Npn \CDossierSizeName
  {
    \bool_gset_true:N \g__cdossier_test_name_size_bool
    \__cdossier_test_original_name_size:
  }
\cs_set_protected:Npn \CDossierSizeHeadline
  {
    \bool_gset_true:N \g__cdossier_test_headline_size_bool
    \__cdossier_test_original_headline_size:
  }
\cs_set_protected:Npn \CDossierSizeSmall
  {
    \bool_gset_true:N \g__cdossier_test_small_size_bool
    \__cdossier_test_original_small_size:
  }
\msg_new:nnn { cdossier-test } { header-layout }
  { Identity~block~layout~assertion~failed:~#1. }
\cs_new_protected:Npn \__cdossier_test_assert_header:
  {
    \bool_if:NF \g__cdossier_test_name_size_bool
      { \msg_fatal:nnn { cdossier-test } { header-layout }
          { name~did~not~use~\token_to_str:N \CDossierSizeName } }
    \bool_if:NF \g__cdossier_test_small_size_bool
      { \msg_fatal:nnn { cdossier-test } { header-layout }
          { contacts~did~not~use~\token_to_str:N \CDossierSizeSmall } }
    \ifnum \CDossierTestExpectedHeadline = 1\relax
      \bool_if:NF \g__cdossier_test_headline_size_bool
        { \msg_fatal:nnn { cdossier-test } { header-layout }
            { headline~did~not~use~\token_to_str:N \CDossierSizeHeadline } }
    \else
      \bool_if:NT \g__cdossier_test_headline_size_bool
        { \msg_fatal:nnn { cdossier-test } { header-layout }
            { absent~headline~used~a~headline~size } }
    \fi
    \dim_compare:nNnF
      { \CDossierRecordHeaderBelowSkip } > { \CDossierRecordSectionAboveSkip }
      { \msg_fatal:nnn { cdossier-test } { header-layout }
          { header-below~spacing~must~exceed~section-above~spacing } }
  }
%% Runs the assertion with one size command's record inverted, as a header that
%% did not call the command (or, for an absent headline, did) would leave it.
%% The assertion must then report #2; its message is recorded, not raised.
\str_new:N \g__cdossier_test_reported_str
\cs_new_protected:Npn \__cdossier_test_control:Nn #1#2
  {
    \str_gclear:N \g__cdossier_test_reported_str
    \bool_gset_inverse:N #1
    \group_begin:
      \cs_set_protected:Npn \msg_fatal:nnn ##1##2##3
        { \str_gset:Nn \g__cdossier_test_reported_str {##3} }
      \__cdossier_test_assert_header:
    \group_end:
    \bool_gset_inverse:N #1
    \str_if_in:NnF \g__cdossier_test_reported_str {#2}
      { \msg_fatal:nnn { cdossier-test } { header-layout }
          { the~control~for~'#2'~did~not~fire } }
  }
\ExplSyntaxOff

\CDossierSetup{
  name = {Ada Lovelace},
  email = {ada.lovelace@example.com},
  phone = {+1 416 555 0142},
  location = {Toronto, Ontario},
}
\ifdefined\CDossierTestHeadline
  \CDossierSetup{headline = {\CDossierTestHeadline}}
\fi

\begin{document}
\MakeCDossierHeader
\ExplSyntaxOn
\__cdossier_test_assert_header:
\__cdossier_test_control:Nn \g__cdossier_test_name_size_bool { name~did~not~use }
\__cdossier_test_control:Nn \g__cdossier_test_small_size_bool { contacts~did~not~use }
\__cdossier_test_control:Nn \g__cdossier_test_headline_size_bool { headline }
\ExplSyntaxOff
\CDossierSection{Experience}
The identity block remains followed by ordinary resume content.
\end{document}
