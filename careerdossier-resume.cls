%% careerdossier-resume.cls
%% Part of the CareerDossierTeX project.
%%
%% Copyright (C) 2026 Amir Sadeghi.
%%
%% This work may be distributed and/or modified under the conditions of the
%% LaTeX Project Public License, either version 1.3c of this license or (at
%% your option) any later version. The latest version of this license is in
%%   https://www.latex-project.org/lppl.txt
%% and version 1.3c or later is part of all distributions of LaTeX version
%% 2008 or later.
%%
%% This work has the LPPL maintenance status `maintained'.
%% The Current Maintainer of this work is Amir Sadeghi.
%%
%% This work consists of the files listed in manifest.txt.
%%
%% careerdossier-resume owns resume-specific page behavior for the English
%% industry dossier: Letter/A4 selection and class options. The section, entry,
%% and list structures it shares with the CV, and the identity and contact
%% logic, live in careerdossier-components; this class only arranges them on
%% the page.
%%
%% Responsibilities: load the base class; select Letter or A4 and delegate
%% geometry to careerdossier-tokens; process the class options, forwarding
%% medium, muted, and entrymeta to careerdossier-components; register the
%% `Resume' running label and enable shared page furniture; and have
%% careerdossier-components define the record structure under this class's
%% message module and key paths.

%% Module graph, checked by tests/lint/run-module-graph.sh:
%% Offers: none
%% Reads: none

\NeedsTeXFormat{LaTeX2e}[2024-11-01]
\ProvidesExplClass {careerdossier-resume} {2026-11-20} {0.12.0}
  {CareerDossierTeX English industry resume class}

%% ---------------------------------------------------------------------------
%% Class options (l3keys). Unsupported keys and choice values are rejected with
%% an actionable message rather than silently ignored.
%% ---------------------------------------------------------------------------
\RequirePackage { l3keys2e }

%% careerdossier-base declares the options the classes share; see `Shared class
%% options' there. This class adds its unknown-option message and its
%% unknown-key handler to the same key path, and sets the two defaults that
%% differ by class. The package is loaded here, before careerdossier-components
%% would load it, because the declarations must exist before
%% \ProcessKeysOptions.
\RequirePackage { careerdossier-base }
\__cdossier_base_declare_shared_options:nn
  { careerdossier-resume } { cdossier / resume }
\__cdossier_base_declare_record_options:nn
  { careerdossier-resume } { cdossier / resume }
\tl_set:Nn \l__cdossier_resume_fontsize_tl { 11pt }
\tl_set:Nn \l__cdossier_resume_margin_tl { narrow }

\msg_new:nnnn { careerdossier-resume } { unknown-option }
  {
    Unknown~class~option~'#1'~for~careerdossier-resume.~
    Supported~options~are~'fontsize',~'margin',~'paper',~'bodyfont',~
    'medium',~'muted',~and~'entrymeta'.
  }
  {
    Supported~options~are~'fontsize'~(10pt,~11pt,~12pt),~
    'margin'~(normal,~narrow),~
    'paper'~(letter,~a4),~
    'bodyfont'~(serif,~sans),~
    'medium'~(print,~screen),~
    'muted'~(italic,~gray,~both,~plain),~and~
    'entrymeta'~(column,~inline,~leader).~Language,~theme,~and~named~font~
    combinations~cannot~be~set~here.
  }

\keys_define:nn { cdossier / resume }
  {
    unknown  .code:n =
      { \msg_error:nnx { careerdossier-resume } { unknown-option }
          { \l_keys_key_str } } ,
  }
\ProcessKeysOptions { cdossier / resume }

\str_if_eq:VnT \l__cdossier_resume_bodyfont_tl { sans }
  { \PassOptionsToPackage { bodyfont = sans } { careerdossier-typography } }
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        fontsize = \l__cdossier_resume_fontsize_tl ,
        margin = \l__cdossier_resume_margin_tl
      }
      { careerdossier-tokens }
  }
%% The class validates the public values; careerdossier-components owns the
%% decisions they make.
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        medium    = \l__cdossier_resume_medium_tl ,
        muted     = \l__cdossier_resume_muted_tl ,
        entrymeta = \l__cdossier_resume_entrymeta_tl
      }
      { careerdossier-components }
  }

%% Load a minimal base class with the resolved body size and paper. The token
%% lists are expanded so article sees literal options such as `10pt,a4paper'.
\use:x
  {
    \exp_not:N \LoadClass
      [ \l__cdossier_resume_fontsize_tl , \l__cdossier_resume_paper_tl ]
      { article }
  }

%% ---------------------------------------------------------------------------
%% Shared modules. careerdossier-components pulls in base, typography (the
%% LuaLaTeX engine guard and fonts), and theme; geometry, enumitem, and hyperref
%% complete the page and link machinery. hyperref loads last; the theme and the
%% other shared modules reach it through hooks that wait for it.
%% ---------------------------------------------------------------------------
\RequirePackage { careerdossier-components }
\RequirePackage { careerdossier-tokens }
\RequirePackage { enumitem }
\RequirePackage { hyperref }
\__cdossier_tokens_apply_body_size:

%% Declare the document type so the shared PDF-metadata code can title this
%% document distinctly from a letter built off the same profile. The title
%% itself is assembled in careerdossier-metadata from the profile name.
\__cdossier_metadata_doctype:n { Resume }

\exp_args:NV \__cdossier_tokens_apply_geometry:n \l__cdossier_resume_paper_tl

\__cdossier_components_runninglabel:n { Resume }
\__cdossier_components_apply_page_furniture:

\setlength { \parindent } { 0pt }
\setlength { \parskip }   { \CDossierRecordParSkip }
%% The shared line-breaking flexibility; see careerdossier-tokens.
\setlength { \emergencystretch } { \CDossierEmergencyStretch }
\CDossierApplyPageBreakPenalties

%% The block below the header stack is a ruled \CDossierSection, so the class
%% names the token that owns that boundary.
\__cdossier_components_headerbelow:N \CDossierRecordHeaderBelowSkip

%% ---------------------------------------------------------------------------
%% The record structure: \CDossierSection, \CDossierSubsection, CDossierEntry,
%% and CDossierItemize. careerdossier-components defines and explains all four.
%% This class gives its message module, its key paths, `cdossier / section' and
%% `cdossier / entry', and the help text for an entry without a title.
%% ---------------------------------------------------------------------------
\__cdossier_components_declare_record_structure:nnn { careerdossier-resume } { cdossier }
  {
    Add~a~title,~for~example: \\
    \c_backslash_str begin \c_left_brace_str CDossierEntry \c_right_brace_str
    [title~=~Data~Scientist]
  }

\endinput
