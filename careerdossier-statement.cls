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
%% select its default title; process fontsize and margin, keeping 12pt,normal as
%% the prose-oriented defaults; store statement-scoped title, running-title,
%% subtitle, application-context, and application-ID metadata; validate name and
%% email for every type and artist website where the header renders; keep the
%% full title in the page-one body and PDF metadata while a separately bounded
%% running title identifies continuation pages, and register that short title
%% with the shared furniture component; forward medium and muted to it; derive
%% every header size, gap, and prose paragraph rhythm from careerdossier-tokens;
%% restyle the two inherited unnumbered heading levels and offer them as
%% \CDossierSection and \CDossierSubsection; keep running furniture out of
%% tagged structure; and allow ordinary prose without imposing a type-specific
%% narrative schema.
%%
%% Why the headings are restyled rather than replaced (#177): \@startsection is
%% where the kernel's tagging support hooks in, so an unnumbered heading there
%% opens a Sect division enclosing the content it introduces and records the
%% heading text as that element's title. A heading hand-built on the shared
%% display primitive -- what the resume and CV use, because their ruled heading
%% needs it -- emits a bare heading element with neither. Replacing only the
%% four visual arguments buys the tokens without paying for them in structure.
%% A statement heading carries no rule: a rule is entry-structured furniture,
%% not prose furniture. Levels below \subsection are outside the calibrated
%% design.
%%
%% Field scoping: `affiliation' is reusable identity data and lives in the
%% shared profile in careerdossier-base; this class displays it when it is set
%% and never requires it. `application-context' and `application-id' describe
%% one application document and stay class-scoped. The shared profile may hold
%% fields a statement does not render -- linkedin, github, location -- which is
%% ordinary cross-document reuse and must never warn.

%% Module graph, checked by tests/lint/run-module-graph.sh (#731):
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

%% careerdossier-base declares the six options every class
%% shares, each with its storage, its accepted values, and its class-named
%% message; see `Shared class options' there (#266). The class adds its own `type'
%% option, its unknown-option message, and its unknown-key handler to the same
%% key path, and sets the two defaults that differ by class.
%% careerdossier-components would load base later anyway; it is loaded here
%% because the declarations must exist before \ProcessKeysOptions.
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

%% l3keys' own choice error reports that the value is not one of a fixed set
%% without saying what that set is, so the class's own choice-valued option
%% below names its accepted values, as the shared ones do. Each message is
%% reached through the matching `<key> / unknown' sub-key, which l3keys runs in
%% place of its stock error.
%% `type' names its values in the message body rather than the first line, so
%% the one-line report stays short; the pairing is the same as the rest.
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
%% The class validates the public values;
%% careerdossier-components owns the page furniture and the de-emphasis role,
%% and therefore owns both resulting decisions (#184, #271).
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
%% The shared line-breaking flexibility every family applies (#272). The
%% policy and its reasoning live with the token in careerdossier-tokens.
\setlength { \emergencystretch } { \CDossierEmergencyStretch }

%% Typographic page-break penalties (#171): see careerdossier-tokens for
%% the shared values and the reasoning for using one strength across families.
\CDossierApplyPageBreakPenalties

%% The shared header stack ends at a boundary against this class's
%% prose section heading, whose gap is calibrated against the paragraph gap
%% rather than against the record classes' ruled furniture (#223). Naming its own token
%% keeps a retune of that heading scale inside this class.
\__cdossier_components_headerbelow:N \CDossierProseHeaderBelowSkip

%% ---------------------------------------------------------------------------
%% Section headings (#177).
%%
%% A statement is continuous prose, so its headings are not the resume's ruled
%% section furniture: no decorative rule, and a smaller, quieter break in the
%% text. What they are is `article''s heading defaults -- \Large (17.28 pt at a
%% 12 pt base), the body typeface, and `article''s own display skips -- none of
%% which belong to the calibrated design.
%%
%% The heading is therefore restyled rather than replaced. `\@startsection' is
%% kept because the kernel's tagging support hooks into it: with tagging
%% active, `\section*' opens a `Sect' division that encloses the heading *and*
%% the content it introduces, and records the heading text as that element's
%% title. A hand-rolled heading built on the shared display primitive emits a
%% bare heading element with neither, so replacing the mechanism to gain the
%% tokens would have paid for them in structure. Only the four arguments that
%% carry visual design change here; the sectioning mechanism does not.
%%
%% Size and typeface come from the shared semantic role and type scale, so a
%% statement heading is the same size as a resume or CV section heading, and
%% the sans heading face is used in both body-font modes. A subsection is set
%% in the same role one step down the scale, at body size: the level is carried
%% by size and spacing, not by a second heading typeface.
%%
%% Both skips are stated as the *complete* gap a reader sees, which costs an
%% explicit subtraction. A heading is a paragraph, and so is the text under it,
%% so TeX contributes `\parskip' on each side beyond whatever the skip asks
%% for -- and in this class `\parskip' is \CDossierProseParSkip, a visible gap.
%% Passing the raw token would render every gap that much wider than the token
%% says, which is precisely the failure #168 removed from the section rule.
%% Subtracting
%% `\parskip' here keeps the token's stated value and the rendered gap the same
%% number, and the smoke fixture asserts that.
%%
%% The subtraction has a hard lower bound: `\@xsect' treats a non-positive
%% after-skip as a request for a *run-in* heading, so a below-token that fell
%% to `\parskip' would silently turn every statement heading into a run-in one.
%% The tokens are set well clear of that, and the fixture asserts the bound
%% rather than clamping it here, so an unusable retune fails loudly.
%% ---------------------------------------------------------------------------
%% The kernel's tagging support reads `\@startsection''s numeric
%% level argument, not its name, to pick the heading's structure depth --
%% level 1 resolves to `/H1', level 2 to `/H2', and so on (#267). The document
%% identity (the name) now owns depth 1, so `\section' and `\subsection' move
%% to depths 2 and 3, keeping the heading hierarchy unskipped underneath it.
%% Both stay starred-only, so neither ever touches `secnumdepth' or a counter;
%% the level argument's only remaining job is this tagging depth.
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
%% interface so one profile's documents are written the same way. Each is a
%% thin wrapper over the restyled unnumbered heading above rather than a second
%% implementation: a statement numbers nothing, and one renderer means the
%% tokens and the tagged structure cannot drift between the two spellings.
%%
%% The parity this claims is now real on both halves (#337). Until then the
%% record classes offered `\CDossierSection' and nothing between it and an entry,
%% so only the section half of the sentence above was true. They now render a
%% second level under the same name, from one shared renderer, for the same
%% reason this class wraps one `\@startsection' twice.
%%
%% \CDossierSection takes the resume's and CV's optional argument too (#690), so
%% a section copied from either is rejected rather than printed: with a single
%% mandatory argument, `[' became the heading and the rest of the option became
%% body text, and the build exited 0. The class supports no key there. The
%% record classes' one key, `entrymeta', sets how entries lay out their
%% metadata, and a statement has no entries. So the key family holds only its
%% unknown-key handler, every key stops the build with an error that names it,
%% and `[]' sets no key and builds as no optional argument does.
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
%% Each part is its own text structure element, so the separator falls
%% between two elements, as it does on the contact line. Left to automatic
%% paragraph tagging, the whole line was one element whose own content held
%% the separator's layout artifact, and VoiceOver announced "vertical line"
%% there while it skipped the contact line's separators (#759). The tagged
%% branch turns paragraph tagging off for
%% this one line, as the heading primitive in careerdossier-typography does,
%% because a text element nested inside the paragraph's own text element is
%% not a valid parent and child. It ends the paragraph itself so tagging is
%% restored only after the line is broken; the header stack's own `\par' then
%% finds vertical mode and does nothing. The untagged branch is the line as it
%% always was.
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

%% The header lines and the gaps between them are emitted by the
%% shared header stack in careerdossier-components, which this class used to
%% duplicate from five separate sites -- each gap attached as a leading skip on
%% the optional block below it (#204). The class now states only which lines are
%% present, in reading order; the component owns the gap between two of them,
%% the paragraph gap inside the header group, and the boundary below the stack.
%%
%% It states them through the public \CDossierHeaderBegin /
%% \CDossierHeaderLine / \CDossierHeaderEnd triple (#224). It used to drive the
%% component's private primitives, which no class may do. The statement cannot
%% reuse \MakeCDossierHeader instead, because its title, subtitle, and context
%% lines interleave with the identity lines rather than following them.
\NewDocumentCommand \MakeCDossierStatementHeader { }
  {
    \__cdossier_statement_validate:
    \par
    \CDossierHeaderBegin
    %% The name is the document identity and outranks the
    %% statement's own title, so it is depth 1 of the shared heading
    %% primitive and the title moves to depth 2 (#267).
    \CDossierHeaderLine
      {
        %% As in \MakeCDossierHeader, the unformatted text is
        %% passed alongside the rendered line so the heading records a `/T' (#305).
        %% \CDossierFieldValue, not \CDossierPrintField -- see the note there
        %% for why a protected command in this argument records the wrong
        %% title rather than no title.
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
