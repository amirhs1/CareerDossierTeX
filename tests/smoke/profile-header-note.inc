% profile-header-note.inc — shared profile for the #857 header-note fixtures:
% a name, a headline, two contact fields, and the optional `note' line that
% \MakeCDossierHeader prints below the contact line. resume-header-note,
% letter-header-note, and cv-header-note all move with an edit here.
\CDossierSetup{
  name     = {Ada Lovelace},
  headline = {Data Scientist},
  email    = {ada@example.com},
  location = {Toronto, ON},
  note     = {Available evenings and weekends},
}
