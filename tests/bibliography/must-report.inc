% must-report.inc — runs a fixture's own comparison again with its property
% broken, and stops the build when the comparison stays silent. It shows that a
% clean build of the fixture is evidence.
%
% \cdossiertest_must_report:nn {<break>} {<comparison>}
%   The break is undone afterward. While the comparison runs, \msg_error:nn is
%   recorded instead of raised.
\ExplSyntaxOn
\bool_new:N \g_cdossiertest_reported_bool
\msg_new:nnn { cdossier-test } { blind-comparison }
  { this~fixture's~comparison~missed~a~property~broken~on~purpose. }
\cs_new_protected:Npn \cdossiertest_must_report:nn #1#2
  {
    \bool_gset_false:N \g_cdossiertest_reported_bool
    \group_begin:
      \cs_set_protected:Npn \msg_error:nn ##1##2
        { \bool_gset_true:N \g_cdossiertest_reported_bool }
      #1
      #2
    \group_end:
    \bool_if:NF \g_cdossiertest_reported_bool
      { \msg_error:nn { cdossier-test } { blind-comparison } }
  }
\ExplSyntaxOff
