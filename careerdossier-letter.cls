%% careerdossier-letter.cls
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
%% careerdossier-letter owns the English industry and academic cover-letter
%% families: Letter/A4 selection, class options, letter-specific metadata keys,
%% the collapsing recipient block, and the letterhead and closing commands.
%% Shared identity and contact logic and the required-`name' validation live in
%% careerdossier-components and careerdossier-base.
%%
%% Responsibilities: select Letter or A4 and delegate geometry to
%% careerdossier-tokens; process the class options, keeping 12pt,normal as the
%% prose-oriented defaults; derive every vertical gap from the shared tokens;
%% render the date, recipient, optional subject, salutation, and closing; and
%% process family=industry|academic as a label- and metadata-only choice with
%% industry as the default.

%% Module graph, checked by tests/lint/run-module-graph.sh:
%% Offers: none
%% Reads: none

\NeedsTeXFormat{LaTeX2e}[2024-11-01]
\ProvidesExplClass {careerdossier-letter} {2026-11-20} {0.12.0}
  {CareerDossierTeX English cover-letter class}

%% ---------------------------------------------------------------------------
%% Class options. The industry family, 12pt body, normal margin, Letter paper,
%% and serif body remain the defaults. Any unsupported option is rejected with
%% an actionable message.
%% ---------------------------------------------------------------------------
\RequirePackage { l3keys2e }
\tl_new:N \l__cdossier_letter_family_tl
\tl_set:Nn \l__cdossier_letter_family_tl { industry }

%% careerdossier-base declares the options the classes share; see `Shared class
%% options' there. This class adds its own `family' option, its unknown-option
%% message, and its unknown-key handler to the same key path, and sets the two
%% defaults that differ by class. The package is loaded here, before
%% careerdossier-components would load it, because the declarations must exist
%% before \ProcessKeysOptions.
\RequirePackage { careerdossier-base }
\__cdossier_base_declare_shared_options:nn
  { careerdossier-letter } { cdossier / letter }
\tl_set:Nn \l__cdossier_letter_fontsize_tl { 12pt }
\tl_set:Nn \l__cdossier_letter_margin_tl { normal }

\msg_new:nnnn { careerdossier-letter } { unknown-option }
  { Unknown~class~option~'#1'~for~careerdossier-letter. }
  {
    Supported~options~are~'family'~(industry,~academic),~
    'fontsize'~(10pt,~11pt,~12pt),~'margin'~(normal,~narrow),~
    'paper'~(letter,~a4),~'bodyfont'~(serif,~sans),~
    'medium'~(print,~screen),~and~
    'muted'~(italic,~gray,~both,~plain).~Language,~theme,~and~named~font~
    combinations~cannot~be~set~here.
  }

%% l3keys' own choice error does not say what the accepted values are, so they
%% are named here, through the `<key> / unknown' sub-key.
\msg_new:nnnn { careerdossier-letter } { unknown-family }
  { Unknown~'family'~value~'#1'~for~careerdossier-letter. }
  {
    The~accepted~values~are~'industry'~(the~default~cover~letter)~and~
    'academic'~(the~academic~cover-letter~family).
  }

\keys_define:nn { cdossier / letter }
  {
    family .choices:nn =
      { industry , academic }
      { \tl_set_eq:NN \l__cdossier_letter_family_tl \l_keys_choice_tl } ,
    family / unknown .code:n =
      { \msg_error:nnn { careerdossier-letter } { unknown-family } {#1} } ,
    family .value_required:n = true ,
    unknown .code:n =
      { \msg_error:nnx { careerdossier-letter } { unknown-option }
          { \l_keys_key_str } } ,
  }
\ProcessKeysOptions { cdossier / letter }

\str_if_eq:VnT \l__cdossier_letter_bodyfont_tl { sans }
  { \PassOptionsToPackage { bodyfont = sans } { careerdossier-typography } }
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        fontsize = \l__cdossier_letter_fontsize_tl ,
        margin = \l__cdossier_letter_margin_tl
      }
      { careerdossier-tokens }
  }
%% The class validates the public values; careerdossier-components owns the
%% decisions they make.
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        medium = \l__cdossier_letter_medium_tl ,
        muted  = \l__cdossier_letter_muted_tl
      }
      { careerdossier-components }
  }

%% A prose letter reads best at a slightly larger default body size than the
%% resume. Explicit fontsize options remain available for all letter families.
\use:x
  {
    \exp_not:N \LoadClass
      [ \l__cdossier_letter_fontsize_tl , \l__cdossier_letter_paper_tl ]
      { article }
  }

%% ---------------------------------------------------------------------------
%% Shared modules. careerdossier-components pulls in base (profile metadata and
%% required-field validation), typography (the LuaLaTeX guard and fonts), and
%% theme; geometry and hyperref complete the page and link machinery. hyperref
%% loads last; the theme and the other shared modules reach it through hooks
%% that wait for it.
%% ---------------------------------------------------------------------------
\RequirePackage { careerdossier-components }
\RequirePackage { careerdossier-tokens }
\RequirePackage { hyperref }
\__cdossier_tokens_apply_body_size:

%% Declare the document type so the shared PDF-metadata code can title this
%% document distinctly from a resume built off the same profile. The title
%% itself is assembled in careerdossier-metadata from the profile name.
\str_if_eq:VnTF \l__cdossier_letter_family_tl { academic }
  { \__cdossier_metadata_doctype:n { Academic~Cover~Letter } }
  { \__cdossier_metadata_doctype:n { Cover~Letter } }

\exp_args:NV \__cdossier_tokens_apply_geometry:n \l__cdossier_letter_paper_tl

\__cdossier_components_runninglabel:n { Cover~Letter }
\__cdossier_components_apply_page_furniture:

%% Block format: no paragraph indentation, paragraphs separated by the letter's
%% own token. For \emergencystretch, see careerdossier-tokens.
\setlength { \parindent }       { 0pt }
\setlength { \parskip }         { \CDossierLetterParSkip }
\setlength { \emergencystretch }{ \CDossierEmergencyStretch }

%% Typographic page-break penalties; see careerdossier-tokens.
\CDossierApplyPageBreakPenalties

%% The block below the header stack is the date line, not a section, so the
%% letter names its own token for that boundary.
\__cdossier_components_headerbelow:N \CDossierLetterHeaderBelowSkip

%% ---------------------------------------------------------------------------
%% Letter metadata.
%%
%% These keys describe a single letter, so they are stored in class-scoped
%% token lists rather than the shared profile property list. Values are stored
%% without expansion so a recipient address may contain \\ and the date may
%% contain \today; a blank value (empty or spaces only) is treated as absent by
%% the rendering logic below. date, salutation, and closing carry English
%% defaults; the recipient fields and subject default to absent.
%% ---------------------------------------------------------------------------
\tl_new:N   \l__cdossier_letter_date_tl
\tl_set:Nn  \l__cdossier_letter_date_tl { \today }
\tl_new:N   \l__cdossier_letter_rcptname_tl
\tl_new:N   \l__cdossier_letter_rcpttitle_tl
\tl_new:N   \l__cdossier_letter_rcptorg_tl
\tl_new:N   \l__cdossier_letter_rcptaddr_tl
\tl_new:N   \l__cdossier_letter_subject_tl
\tl_new:N   \l__cdossier_letter_salutation_tl
\tl_set:Nn  \l__cdossier_letter_salutation_tl { Dear~Hiring~Manager, }
\tl_new:N   \l__cdossier_letter_closing_tl
\tl_set:Nn  \l__cdossier_letter_closing_tl { Sincerely, }

\bool_new:N \l__cdossier_letter_printed_bool

\msg_new:nnnn { careerdossier-letter } { unknown-meta-key }
  { Unknown~\c_backslash_str CDossierLetterSetup~key~'#1'. }
  {
    The~supported~keys~are:~date,~recipient-name,~recipient-title,~
    recipient-organization,~recipient-address,~subject,~salutation,~closing.
  }

\keys_define:nn { cdossier / letterdata }
  {
    date                   .tl_set:N = \l__cdossier_letter_date_tl ,
    date                   .value_required:n = true ,
    recipient-name         .tl_set:N = \l__cdossier_letter_rcptname_tl ,
    recipient-name         .value_required:n = true ,
    recipient-title        .tl_set:N = \l__cdossier_letter_rcpttitle_tl ,
    recipient-title        .value_required:n = true ,
    recipient-organization .tl_set:N = \l__cdossier_letter_rcptorg_tl ,
    recipient-organization .value_required:n = true ,
    recipient-address      .tl_set:N = \l__cdossier_letter_rcptaddr_tl ,
    recipient-address      .value_required:n = true ,
    subject                .tl_set:N = \l__cdossier_letter_subject_tl ,
    subject                .value_required:n = true ,
    salutation             .tl_set:N = \l__cdossier_letter_salutation_tl ,
    salutation             .value_required:n = true ,
    closing                .tl_set:N = \l__cdossier_letter_closing_tl ,
    closing                .value_required:n = true ,
    unknown                .code:n =
      { \msg_error:nnx { careerdossier-letter } { unknown-meta-key }
          { \l_keys_key_str } } ,
  }

%% \CDossierLetterSetup { key = value, ... }
\NewDocumentCommand \CDossierLetterSetup { m }
  { \keys_set:nn { cdossier / letterdata } {#1} }

%% ---------------------------------------------------------------------------
%% Recipient block.
%%
%% The recipient name, title, organization, and address are printed in a fixed
%% logical order, each on its own line, with a line break inserted only between
%% present lines. A missing field therefore leaves no blank line, and when every
%% field is absent the caller omits the block entirely.
%%
%% The whole block is one paragraph, so a bare `\\' would leave no character
%% between two lines in the tagged text: `Casey ReaderExample Company'.
%% `\pdffakespace' emits a real, zero-width U+0020; see
%% careerdossier-components.sty for the mechanism and the untagged fallback.
%%
%% The fake space hangs off `\\' itself, for the length of this block only,
%% and not off the four call sites below: a recipient address takes its own
%% `\\' inside the field value, which never passes through
%% \__cdossier_letter_rcptline:N.
%%
%% The `\mbox' is load-bearing. `\pdffakespace' expands to a zero-width *skip*,
%% and glue on either side of a forced line break is discarded; boxed, it
%% survives the break.
%% ---------------------------------------------------------------------------
\cs_new_protected:Npn \__cdossier_letter_origcr: { }

\cs_new_protected:Npn \__cdossier_letter_rcptline:N #1
  {
    \tl_if_blank:VF #1
      {
        \bool_if:NT \l__cdossier_letter_printed_bool
          { \\ [ \CDossierLetterRecipientLineGapSkip ] }
        \tl_use:N #1
        \bool_set_true:N \l__cdossier_letter_printed_bool
      }
  }
\cs_new_protected:Npn \__cdossier_letter_recipient:
  {
    \group_begin:
      %% Captured here, not at load time: \\ is whatever the surrounding
      %% context has made it, and the redefinition must not outlive the block.
      %% The saved command keeps the optional-argument scan of `\\[<skip>]'.
      \cs_set_eq:NN \__cdossier_letter_origcr: \\
      \cs_set_protected:Npn \\
        { \mbox { \pdffakespace } \__cdossier_letter_origcr: }
      \bool_set_false:N \l__cdossier_letter_printed_bool
      \__cdossier_letter_rcptline:N \l__cdossier_letter_rcptname_tl
      \__cdossier_letter_rcptline:N \l__cdossier_letter_rcpttitle_tl
      \__cdossier_letter_rcptline:N \l__cdossier_letter_rcptorg_tl
      \__cdossier_letter_rcptline:N \l__cdossier_letter_rcptaddr_tl
    \group_end:
  }

%% True when at least one recipient field is present.
\prg_new_protected_conditional:Npnn \__cdossier_letter_has_recipient: { T }
  {
    \bool_lazy_any:nTF
      {
        { ! \tl_if_blank_p:V \l__cdossier_letter_rcptname_tl  }
        { ! \tl_if_blank_p:V \l__cdossier_letter_rcpttitle_tl }
        { ! \tl_if_blank_p:V \l__cdossier_letter_rcptorg_tl   }
        { ! \tl_if_blank_p:V \l__cdossier_letter_rcptaddr_tl  }
      }
      { \prg_return_true: }
      { \prg_return_false: }
  }

%% ---------------------------------------------------------------------------
%% \MakeCDossierLetterhead -- the letter opening: centered sender identity,
%% date, recipient block, optional subject, and salutation. Each optional block
%% and the vertical space that follows it are emitted together, so a blank date,
%% recipient, subject, or salutation leaves no gap; with a blank salutation the
%% body takes its place. \MakeCDossierHeader validates `name' and contributes
%% the header -> date boundary, \CDossierLetterHeaderBelowSkip.
%% ---------------------------------------------------------------------------
\NewDocumentCommand \MakeCDossierLetterhead { }
  {
    \MakeCDossierHeader
    \par
    \tl_if_blank:VF \l__cdossier_letter_date_tl
      {
        \noindent { \CDossierBodyStyle \tl_use:N \l__cdossier_letter_date_tl }
        \par
        \addvspace { \CDossierLetterBlockSkip }
      }
    \__cdossier_letter_has_recipient:T
      {
        \noindent { \CDossierBodyStyle \__cdossier_letter_recipient: }
        \par
        \addvspace { \CDossierLetterBlockSkip }
      }
    \tl_if_blank:VF \l__cdossier_letter_subject_tl
      {
        \noindent { \CDossierSubjectStyle \tl_use:N \l__cdossier_letter_subject_tl }
        \par
        \addvspace { \CDossierLetterBlockSkip }
      }
    \tl_if_blank:VF \l__cdossier_letter_salutation_tl
      {
        \noindent { \CDossierBodyStyle \tl_use:N \l__cdossier_letter_salutation_tl }
        \par
        \addvspace { \CDossierLetterBodyAboveSkip }
      }
  }

%% ---------------------------------------------------------------------------
%% \MakeCDossierClosing -- the letter close: the configured closing, signature
%% space, and the profile name. Validates `name' because it prints it.
%%
%% A blank closing drops only the closing line and its paragraph space; the
%% body's closing edge, \CDossierLetterBodyBelowSkip, the signature space, and
%% the name stay. The \nobreak below stays outside that guard: with no closing
%% line it follows the \addvspace glue, which remains the one legal break
%% between the body and the name.
%%
%% The \nobreak before the signature gap keeps the closing text with the name.
%% They are two one-line paragraphs, so \clubpenalty and \widowpenalty never see
%% the boundary between them, and \vspace's glue there is a legal breakpoint.
%%
%% It is not a token, because only an infinite penalty has an effect here; see
%% ARCHITECTURE.md, "Page-break penalties". It cannot overflow a page: the
%% two-line block breaks at the \addvspace above instead.
%% ---------------------------------------------------------------------------
\NewDocumentCommand \MakeCDossierClosing { }
  {
    \__cdossier_base_require_name:N \MakeCDossierClosing
    \par
    \addvspace { \CDossierLetterBodyBelowSkip }
    \tl_if_blank:VF \l__cdossier_letter_closing_tl
      {
        \noindent { \CDossierBodyStyle \tl_use:N \l__cdossier_letter_closing_tl }
        \par
      }
    \nobreak
    \vspace { \CDossierLetterSignatureGapSkip }
    \noindent { \CDossierBodyStyle \CDossierPrintField { name } }
    \par
  }

\endinput
