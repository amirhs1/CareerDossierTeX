% profile-name-email.inc — shared profile: a name and an email, the setup
% most regression tests need. l3build copies it from
% tests/regression/support/ into the test directory before each run. Input it
% in the preamble, before \START, so that its file name never enters the
% capture window. Every test that inputs it moves with an edit here.
\CDossierSetup{
  name = {Ada Lovelace},
  email = {ada@example.com},
}
