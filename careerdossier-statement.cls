%% careerdossier-statement.cls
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
%% careerdossier-statement owns the shared English statement document model:
%% Letter/A4 geometry, statement-scoped metadata, type-specific validation,
%% the first-page identity block, and continuation-page furniture. Shared
%% profile storage and link/separator rendering remain in the base and
%% components modules.
%%
%% Responsibilities: take one of seven `type' values (default `interest') and
%% select its default title; process the class options, keeping 12pt,normal as
%% the prose-oriented defaults; store statement-scoped title, running-title,
%% subtitle, application-context, and application-ID metadata; validate name and
%% email for every type and artist website where the header renders; keep the
%% full title in the page-one body and PDF metadata, and register the shorter
%% running title with the shared page furniture; restyle the two inherited
%% unnumbered heading levels and offer them as \CDossierSection and
%% \CDossierSubsection; and allow ordinary prose without imposing a
%% type-specific narrative schema.
%%
%% Field scoping: `affiliation' is reusable identity data and lives in the
%% shared profile in careerdossier-base; this class displays it when it is set
%% and never requires it. `application-context' and `application-id' describe
%% one application document and stay class-scoped. The shared profile may hold
%% fields a statement does not render; that must never warn.

%% Module graph, checked by tests/lint/run-module-graph.sh:
%% Offers: none
%% Reads: \@startsection \z@

\NeedsTeXFormat{LaTeX2e}[2024-11-01]
\ProvidesExplClass {careerdossier-statement} {2026-11-20} {0.12.0}
  {CareerDossierTeX English statement class}

%% ---------------------------------------------------------------------------
%% Statement type. Interest is the default so authors can create a
%% statement without opting into a type-specific validation contract.
%% ---------------------------------------------------------------------------
\RequirePackage { l3keys2e }
\tl_new:N   \l__cdossier_statement_type_tl
\tl_set:Nn  \l__cdossier_statement_type_tl { interest }

%% careerdossier-base declares the options the classes share; see `Shared class
%% options' there. This class adds its own `type' option, its unknown-option
%% message, and its unknown-key handler to the same key path, and sets the two
%% defaults that differ by class. The package is loaded here, before
%% careerdossier-components would load it, because the declarations must exist
%% before \ProcessKeysOptions.
\RequirePackage { careerdossier-base }
\__cdossier_base_declare_shared_options:nn
  { careerdossier-statement } { cdossier / statement }
\tl_set:Nn \l__cdossier_statement_fontsize_tl { 12pt }
\tl_set:Nn \l__cdossier_statement_margin_tl { normal }

\msg_new:nnnn { careerdossier-statement } { unknown-option }
  { Unknown~class~option~'#1'~for~careerdossier-statement. }
  {
    Supported~options~are~'type'~(interest,~research,~teaching,~
    teaching-philosophy,~diversity,~artist,~purpose),~
    'fontsize'~(10pt,~11pt,~12pt),~'margin'~(normal,~narrow),~
    'paper'~(letter,~a4),~
    'bodyfont'~(serif,~sans),~
    'medium'~(print,~screen),~and~
    'muted'~(italic,~gray,~both,~plain).~Language,~theme,~and~named~font~
    combinations~cannot~be~set~here.
  }

%% l3keys' own choice error does not say what the accepted values are, so they
%% are named here, through the `<key> / unknown' sub-key. `type' names them in
%% the message body, so the one-line report stays short.
\msg_new:nnnn { careerdossier-statement } { unknown-type }
  { Unknown~statement~type~'#1'. }
  {
    The~accepted~types~are:~interest,~research,~teaching,~
    teaching-philosophy,~diversity,~artist,~purpose.
  }

\keys_define:nn { cdossier / statement }
  {
    type .choices:nn =
      {
        interest , research , teaching , teaching-philosophy ,
        diversity , artist , purpose
      }
      { \tl_set_eq:NN \l__cdossier_statement_type_tl \l_keys_choice_tl } ,
    type / unknown .code:n =
      { \msg_error:nnn { careerdossier-statement } { unknown-type } {#1} } ,
    type .value_required:n = true ,
    unknown .code:n =
      { \msg_error:nnx { careerdossier-statement } { unknown-option }
          { \l_keys_key_str } } ,
  }
\ProcessKeysOptions { cdossier / statement }

\str_if_eq:VnT \l__cdossier_statement_bodyfont_tl { sans }
  { \PassOptionsToPackage { bodyfont = sans } { careerdossier-typography } }
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        fontsize = \l__cdossier_statement_fontsize_tl ,
        margin = \l__cdossier_statement_margin_tl
      }
      { careerdossier-tokens }
  }
%% The class validates the public values; careerdossier-components owns the
%% decisions they make.
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        medium = \l__cdossier_statement_medium_tl ,
        muted  = \l__cdossier_statement_muted_tl
      }
      { careerdossier-components }
  }

\use:x
  {
    \exp_not:N \LoadClass
      [ \l__cdossier_statement_fontsize_tl , \l__cdossier_statement_paper_tl ]
      { article }
  }

\RequirePackage { careerdossier-components }
\RequirePackage { careerdossier-tokens }
\RequirePackage { hyperref }
\__cdossier_tokens_apply_body_size:

\exp_args:NV \__cdossier_tokens_apply_geometry:n \l__cdossier_statement_paper_tl
\setlength { \parindent }        { 0pt }
\setlength { \parskip }          { \CDossierProseParSkip }
%% The shared line-breaking flexibility; see careerdossier-tokens.
\setlength { \emergencystretch } { \CDossierEmergencyStretch }

%% Typographic page-break penalties; see careerdossier-tokens.
\CDossierApplyPageBreakPenalties

%% The block below the header stack is prose or a prose section heading, so the
%% class names its own token for that boundary.
\__cdossier_components_headerbelow:N \CDossierProseHeaderBelowSkip

%% ---------------------------------------------------------------------------
%% Section headings.
%%
%% A statement is continuous prose, so its headings carry no rule and make a
%% smaller, quieter break than the record classes' section furniture.
%%
%% The heading is restyled and not replaced. `\@startsection' must stay,
%% because the kernel's tagging support hooks into it: `\section*' opens a
%% `Sect' division that encloses the heading *and* the content it introduces,
%% and records the heading text as that element's title. A heading built on the
%% shared display primitive would have neither. Only the arguments that carry
%% visual design change here. Levels below \subsection are outside the
%% calibrated design.
%%
%% Size and typeface come from the shared semantic role and type scale. A
%% subsection is set in the same role one step down the scale: the level is
%% carried by size and spacing, not by a second heading typeface.
%%
%% Both skips are stated as the *complete* gap a reader sees, which costs an
%% explicit subtraction. A heading is a paragraph, and so is the text under it,
%% so TeX contributes `\parskip', here \CDossierProseParSkip, on each side
%% beyond whatever the skip asks for.
%%
%% The subtraction has a hard lower bound: `\@xsect' treats a non-positive
%% after-skip as a request for a *run-in* heading, so a below-token that fell
%% to `\parskip' would silently turn every statement heading into a run-in one.
%% The smoke fixture asserts the bound; it is not clamped here, so an unusable
%% retune fails loudly.
%%
%% The kernel's tagging support reads `\@startsection''s numeric level argument,
%% not its name, to pick the heading's structure depth. The name owns depth 1,
%% so `\section' and `\subsection' take depths 2 and 3. Both stay starred-only,
%% so neither touches `secnumdepth' or a counter.
%% ---------------------------------------------------------------------------
\ExplSyntaxOff
\makeatletter
\renewcommand \section
  {
    \@startsection {section} {2} {\z@}
      {-\dimexpr \CDossierProseSectionAboveSkip - \parskip \relax}
      {\dimexpr \CDossierProseSectionBelowSkip - \parskip \relax}
      {\CDossierSectionStyle \CDossierSizeSection}
  }
\renewcommand \subsection
  {
    \@startsection {subsection} {3} {\z@}
      {-\dimexpr \CDossierProseSubsectionAboveSkip - \parskip \relax}
      {\dimexpr \CDossierProseSubsectionBelowSkip - \parskip \relax}
      {\CDossierSectionStyle \CDossierSizeBody}
  }
\makeatother
\ExplSyntaxOn

%% \CDossierSection {title} and \CDossierSubsection {title} -- the class's own
%% names for the two calibrated heading levels, matching the resume and CV
%% interface. Each is a thin wrapper over the restyled unnumbered heading above,
%% so the tokens and the tagged structure cannot drift between the two
%% spellings.
%%
%% \CDossierSection takes the record classes' optional argument so that a
%% section copied from either is rejected and not printed as body text. A
%% statement has no entries, so it supports no key there: the key family holds
%% only its unknown-key handler, and `[]' builds as no optional argument does.
%% \CDossierSubsection takes no optional argument in any class.
\msg_new:nnnn { careerdossier-statement } { unknown-section-key }
  { Unknown~CDossierSection~key~'#1'. }
  { The~statement~class~supports~no~CDossierSection~key. }

\keys_define:nn { cdossier / statement / section }
  {
    unknown .code:n =
      { \msg_error:nnx { careerdossier-statement } { unknown-section-key }
          { \l_keys_key_str } } ,
  }

\NewDocumentCommand \CDossierSection { O{} m }
  {
    \keys_set:nn { cdossier / statement / section } {#1}
    \section* {#2}
  }
\NewDocumentCommand \CDossierSubsection { m }
  { \subsection* {#1} }

%% ---------------------------------------------------------------------------
%% Type defaults and displayed contact set.
%% ---------------------------------------------------------------------------
\tl_new:N \l__cdossier_statement_default_title_tl
\tl_new:N \l__cdossier_statement_default_running_title_tl
\tl_new:N \l__cdossier_statement_title_tl
\tl_new:N \l__cdossier_statement_running_title_tl
\clist_new:N \l__cdossier_statement_contacts_clist

\cs_new_protected:Npn \__cdossier_statement_select_defaults:
  {
    \str_case:VnF \l__cdossier_statement_type_tl
      {
        { interest }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl
              { Statement~of~Interest }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl
              { Statement~of~Interest }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
        { research }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl { Research~Statement }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl { Research~Statement }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website , scholar , orcid }
          }
        { teaching }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl { Teaching~Statement }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl { Teaching~Statement }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
        { teaching-philosophy }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl
              { Statement~of~Teaching~Philosophy }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl
              { Teaching~Philosophy }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
        { diversity }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl
              { Statement~of~Contributions~to~Equity,~Diversity,~Inclusion,~and~Accessibility }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl
              { EDIA~Statement }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
        { artist }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl { Artist~Statement }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl { Artist~Statement }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
        { purpose }
          {
            \tl_set:Nn \l__cdossier_statement_default_title_tl { Statement~of~Purpose }
            \tl_set:Nn \l__cdossier_statement_default_running_title_tl { Statement~of~Purpose }
            \clist_set:Nn \l__cdossier_statement_contacts_clist
              { email , phone , website }
          }
      }
      { }
    \tl_set_eq:NN \l__cdossier_statement_title_tl
      \l__cdossier_statement_default_title_tl
    \tl_set_eq:NN \l__cdossier_statement_running_title_tl
      \l__cdossier_statement_default_running_title_tl
  }
\__cdossier_statement_select_defaults:

%% The full display title, not its abbreviated page-furniture counterpart,
%% becomes the shared PDF document type.
\exp_args:NV \__cdossier_metadata_doctype:n
  \l__cdossier_statement_title_tl

%% ---------------------------------------------------------------------------
%% Statement-scoped metadata. Blank title overrides restore their type default;
%% other blank values are simply absent when the header renders.
%% ---------------------------------------------------------------------------
\tl_new:N \l__cdossier_statement_subtitle_tl
\tl_new:N \l__cdossier_statement_context_tl
\tl_new:N \l__cdossier_statement_application_id_tl

\msg_new:nnnn { careerdossier-statement } { unknown-meta-key }
  { Unknown~\c_backslash_str CDossierStatementSetup~key~'#1'. }
  {
    The~supported~keys~are:~title,~running-title,~subtitle,~
    application-context,~application-id.
  }

\cs_new_protected:Npn \__cdossier_statement_set_title:n #1
  {
    \tl_set:Nn \l__cdossier_statement_title_tl {#1}
    \tl_if_blank:VT \l__cdossier_statement_title_tl
      {
        \tl_set_eq:NN \l__cdossier_statement_title_tl
          \l__cdossier_statement_default_title_tl
      }
    \exp_args:NV \__cdossier_metadata_doctype:n
      \l__cdossier_statement_title_tl
  }

\cs_new_protected:Npn \__cdossier_statement_set_running_title:n #1
  {
    \tl_set:Nn \l__cdossier_statement_running_title_tl {#1}
    \tl_if_blank:VT \l__cdossier_statement_running_title_tl
      {
        \tl_set_eq:NN \l__cdossier_statement_running_title_tl
          \l__cdossier_statement_default_running_title_tl
      }
  }

\keys_define:nn { cdossier / statementdata }
  {
    title .code:n = { \__cdossier_statement_set_title:n {#1} } ,
    title .value_required:n = true ,
    running-title .code:n =
      { \__cdossier_statement_set_running_title:n {#1} } ,
    running-title .value_required:n = true ,
    subtitle .tl_set:N = \l__cdossier_statement_subtitle_tl ,
    subtitle .value_required:n = true ,
    application-context .tl_set:N = \l__cdossier_statement_context_tl ,
    application-context .value_required:n = true ,
    application-id .tl_set:N = \l__cdossier_statement_application_id_tl ,
    application-id .value_required:n = true ,
    unknown .code:n =
      { \msg_error:nnx { careerdossier-statement } { unknown-meta-key }
          { \l_keys_key_str } } ,
  }

\NewDocumentCommand \CDossierStatementSetup { m }
  { \keys_set:nn { cdossier / statementdata } {#1} }

\__cdossier_components_runninglabel:n
  { \tl_use:N \l__cdossier_statement_running_title_tl }
\__cdossier_components_apply_page_furniture:

%% ---------------------------------------------------------------------------
%% Header rendering and validation.
%% ---------------------------------------------------------------------------
\cs_new_protected:Npn \__cdossier_statement_validate:
  {
    \__cdossier_base_require_name:N \MakeCDossierStatementHeader
    \__cdossier_base_require_field:n { email }
    \str_if_eq:VnT \l__cdossier_statement_type_tl { artist }
      { \__cdossier_base_require_field:n { website } }
  }

%% The application line: the context, then the application ID, with the
%% shared ` | ' separator between them only when both are present.
%%
%% Each part must be its own text structure element, so that the separator falls
%% between two elements, as it does on the contact line: inside one element's
%% content, VoiceOver announces the separator's artifact as "vertical line". The
%% tagged branch turns paragraph tagging off for this one line, because a text
%% element nested inside the paragraph's own is not a valid parent and child.
%% It ends the paragraph itself, so that tagging is restored only after the line
%% is broken; the header stack's own `\par' then does nothing.
\cs_new_protected:Npn \__cdossier_statement_contextline:
  {
    \tag_if_active:TF
      {
        \UseTaggingSocket { para/off }
        \__cdossier_statement_contextparts:
        \par
        \UseTaggingSocket { para/restore }
      }
      { \__cdossier_statement_contextparts: }
  }

\cs_new_protected:Npn \__cdossier_statement_contextparts:
  {
    \tl_if_blank:VF \l__cdossier_statement_context_tl
      {
        \__cdossier_typography_text_content:n
          { \tl_use:N \l__cdossier_statement_context_tl }
      }
    \bool_lazy_and:nnT
      { ! \tl_if_blank_p:V \l__cdossier_statement_context_tl }
      { ! \tl_if_blank_p:V \l__cdossier_statement_application_id_tl }
      { \__cdossier_components_sep: }
    \tl_if_blank:VF \l__cdossier_statement_application_id_tl
      {
        \__cdossier_typography_text_content:n
          { Application~ID:~\tl_use:N \l__cdossier_statement_application_id_tl }
      }
  }

%% The class states only which lines are present, in reading order; the shared
%% header stack in careerdossier-components owns every gap. The statement cannot
%% use \MakeCDossierHeader instead, because its title, subtitle, and context
%% lines interleave with the identity lines.
\NewDocumentCommand \MakeCDossierStatementHeader { }
  {
    \__cdossier_statement_validate:
    \par
    \CDossierHeaderBegin
    %% The name is the document identity and outranks the statement's own title,
    %% so it is depth 1 and the title depth 2.
    \CDossierHeaderLine
      {
        %% As in \MakeCDossierHeader, the unformatted text is passed alongside
        %% the rendered line for the heading's `/T'. See the note there for why
        %% it must be \CDossierFieldValue and not \CDossierPrintField.
        \__cdossier_typography_heading:nnn { 1 }
          { \CDossierFieldValue { name } }
          {
            \CDossierNameStyle \CDossierSizeName
            \CDossierPrintField { name }
          }
      }
    \CDossierHeaderLine
      {
        \__cdossier_typography_heading:nnn { 2 }
          { \tl_use:N \l__cdossier_statement_title_tl }
          {
            \CDossierSectionStyle \CDossierSizeDocumentTitle
            \tl_use:N \l__cdossier_statement_title_tl
          }
      }
    \tl_if_blank:VF \l__cdossier_statement_subtitle_tl
      {
        \CDossierHeaderLine
          {
            \CDossierHeadlineStyle \CDossierSizeHeadline
            \tl_use:N \l__cdossier_statement_subtitle_tl
          }
      }
    \CDossierIfFieldTF { affiliation }
      {
        \CDossierHeaderLine
          {
            \CDossierBodyStyle \CDossierSizeBody
            \CDossierPrintField { affiliation }
          }
      }
      { }
    \bool_lazy_or:nnT
      { ! \tl_if_blank_p:V \l__cdossier_statement_context_tl }
      { ! \tl_if_blank_p:V \l__cdossier_statement_application_id_tl }
      {
        \CDossierHeaderLine
          {
            \CDossierMutedStyle \CDossierSizeSmall
            \__cdossier_statement_contextline:
          }
      }
    \CDossierHeaderLine
      {
        \CDossierBodyStyle \CDossierSizeSmall
        \__cdossier_components_contactparagraph:N
          \l__cdossier_statement_contacts_clist
      }
    \CDossierHeaderEnd
  }

\endinput
