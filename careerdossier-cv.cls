%% careerdossier-cv.cls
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
%% careerdossier-cv owns the academic-CV vertical slice: Letter/A4 selection,
%% multi-page flow, and the dependency-free manual-publication list. Shared
%% geometry, page furniture, type, rhythm, rules, list metrics, profile, links,
%% typography, and BibLaTeX formatting remain in their corresponding modules.
%% BibLaTeX is intentionally not loaded here; a CV without an external
%% bibliography must build without BibLaTeX or Biber.
%%
%% Responsibilities: select Letter or A4 and delegate geometry to
%% careerdossier-tokens; process the class options, forwarding medium, muted,
%% and entrymeta to careerdossier-components; register the `Curriculum Vitae'
%% running label and enable shared page furniture; have careerdossier-components
%% define the record structure under this class's message module and key paths;
%% and own the manual-publication list and its source-order numbering.
%%
%% Not this file: shared metadata, contact-link normalization, bibliography
%% formatting, or font selection.

%% Module graph, checked by tests/lint/run-module-graph.sh:
%% Offers: none
%% Reads: \@auxout \@filesw \c@enumi

\NeedsTeXFormat{LaTeX2e}[2024-11-01]
\ProvidesExplClass {careerdossier-cv} {2026-11-20} {0.12.0}
  {CareerDossierTeX English academic CV class}

\RequirePackage { l3keys2e }

%% careerdossier-base declares the options the classes share; see `Shared class
%% options' there. This class adds its unknown-option message and its
%% unknown-key handler to the same key path, and sets the two defaults that
%% differ by class. The package is loaded here, before careerdossier-components
%% would load it, because the declarations must exist before
%% \ProcessKeysOptions.
\RequirePackage { careerdossier-base }
\__cdossier_base_declare_shared_options:nn
  { careerdossier-cv } { cdossier / cv }
\__cdossier_base_declare_record_options:nn
  { careerdossier-cv } { cdossier / cv }
\tl_set:Nn \l__cdossier_cv_fontsize_tl { 12pt }
\tl_set:Nn \l__cdossier_cv_margin_tl { normal }

\msg_new:nnnn { careerdossier-cv } { unknown-option }
  {
    Unknown~class~option~'#1'~for~careerdossier-cv.~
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

\keys_define:nn { cdossier / cv }
  {
    unknown  .code:n =
      { \msg_error:nnx { careerdossier-cv } { unknown-option } { \l_keys_key_str } } ,
  }
\ProcessKeysOptions { cdossier / cv }

\str_if_eq:VnT \l__cdossier_cv_bodyfont_tl { sans }
  { \PassOptionsToPackage { bodyfont = sans } { careerdossier-typography } }
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        fontsize = \l__cdossier_cv_fontsize_tl ,
        margin = \l__cdossier_cv_margin_tl
      }
      { careerdossier-tokens }
  }
%% The class validates the public values; careerdossier-components owns the
%% decisions they make.
\use:x
  {
    \exp_not:N \PassOptionsToPackage
      {
        medium    = \l__cdossier_cv_medium_tl ,
        muted     = \l__cdossier_cv_muted_tl ,
        entrymeta = \l__cdossier_cv_entrymeta_tl
      }
      { careerdossier-components }
  }

\use:x
  {
    \exp_not:N \LoadClass
      [ \l__cdossier_cv_fontsize_tl , \l__cdossier_cv_paper_tl ]
      { article }
  }

\RequirePackage { careerdossier-components }
\RequirePackage { careerdossier-tokens }
\RequirePackage { enumitem }
\RequirePackage { hyperref }
\__cdossier_tokens_apply_body_size:

\__cdossier_metadata_doctype:n { Curriculum~Vitae }

\exp_args:NV \__cdossier_tokens_apply_geometry:n \l__cdossier_cv_paper_tl

\setlength { \parindent } { 0pt }
\setlength { \parskip }   { \CDossierRecordParSkip }

%% The shared line-breaking flexibility; see careerdossier-tokens.
\setlength { \emergencystretch } { \CDossierEmergencyStretch }

\__cdossier_components_runninglabel:n { Curriculum~Vitae }
\__cdossier_components_apply_page_furniture:
\CDossierApplyPageBreakPenalties

%% The block below the header stack is a ruled \CDossierSection, so the class
%% names the token that owns that boundary.
\__cdossier_components_headerbelow:N \CDossierRecordHeaderBelowSkip

%% The record structure: \CDossierSection, \CDossierSubsection, CDossierEntry,
%% and CDossierItemize. careerdossier-components defines and explains all four.
%% This class gives its message module, its key paths, `cdossier / cv / section'
%% and `cdossier / cv / entry', and the help text for an entry without a title.
\__cdossier_components_declare_record_structure:nnn { careerdossier-cv } { cdossier / cv }
  { Add~a~title,~for~example:~\c_backslash_str begin\c_left_brace_str CDossierEntry\c_right_brace_str [title~=~Research~Fellow]. }

%% ---------------------------------------------------------------------------
%% Manual publications.
%%
%% This source-order list belongs to the CV class because it is ordinary CV
%% content, not bibliography-database interoperability. It deliberately uses no
%% BibLaTeX command, so users can maintain a small publication list without
%% installing BibLaTeX or running Biber.
%% ---------------------------------------------------------------------------
\bool_new:N \l__cdossier_cv_publications_active_bool
\tl_new:N   \l__cdossier_cv_publication_authors_tl
\tl_new:N   \l__cdossier_cv_publication_title_tl
\tl_new:N   \l__cdossier_cv_publication_venue_tl
\tl_new:N   \l__cdossier_cv_publication_date_tl
\tl_new:N   \l__cdossier_cv_publication_doi_tl
\tl_new:N   \l__cdossier_cv_publication_url_tl
\tl_new:N   \l__cdossier_cv_publication_note_tl
\tl_new:N   \l__cdossier_cv_publication_target_tl
\tl_new:N   \l__cdossier_cv_publication_shown_tl
\seq_new:N  \l__cdossier_cv_publication_details_seq

\msg_new:nnnn { careerdossier-cv } { publication-outside-list }
  { \c_backslash_str CDossierPublication~may~only~be~used~inside~CDossierPublications. }
  {
    Wrap~publication~entries~in~
    \c_backslash_str begin\c_left_brace_str CDossierPublications\c_right_brace_str
    ~...~
    \c_backslash_str end\c_left_brace_str CDossierPublications\c_right_brace_str .
  }
\msg_new:nnnn { careerdossier-cv } { publication-missing-field }
  { A~manual~publication~is~missing~its~required~'#1'~field. }
  {
    Every~\c_backslash_str CDossierPublication~needs~nonblank~'authors'~and~
    'title'~keys.
  }
\msg_new:nnnn { careerdossier-cv } { unknown-publication-key }
  { Unknown~\c_backslash_str CDossierPublication~key~'#1'. }
  { The~supported~keys~are:~authors,~title,~venue,~date,~doi,~url,~note. }
\msg_new:nnnn { careerdossier-cv } { unknown-publications-key }
  { Unknown~CDossierPublications~key~'#1'. }
  { The~only~supported~key~is~'numbering'. }
\msg_new:nnnn { careerdossier-cv } { unknown-numbering }
  { Unknown~'numbering'~value~'#1'~for~CDossierPublications. }
  {
    The~accepted~values~are~'restart'~(each~list~numbers~from~1)~and~
    'continue'~(this~list~carries~on~from~the~last~one).
  }

%% Numbering across grouped lists.
%%
%% `restart', the default, makes each CDossierPublications a self-contained
%% list whose first item is `1)'. `continue' is for a document whose numbers
%% must identify a publication across several groups.
%%
%% `continue' resumes from the final number of the *preceding* list, not from a
%% running total, so a `restart' list in between resets what a later `continue'
%% picks up. That keeps the key local to the list it appears on.
\tl_new:N \l__cdossier_cv_publications_numbering_tl
\int_new:N \g__cdossier_cv_publications_carry_int

\keys_define:nn { cdossier / publications }
  {
    numbering .choices:nn =
      { restart , continue }
      { \tl_set_eq:NN \l__cdossier_cv_publications_numbering_tl \l_keys_choice_tl } ,
    numbering / unknown .code:n =
      { \msg_error:nnn { careerdossier-cv } { unknown-numbering } {#1} } ,
    numbering .value_required:n = true ,
    unknown .code:n =
      {
        \msg_error:nnx { careerdossier-cv } { unknown-publications-key }
          { \l_keys_key_str }
      } ,
  }

\keys_define:nn { cdossier / publication }
  {
    authors .tl_set:N = \l__cdossier_cv_publication_authors_tl ,
    title   .tl_set:N = \l__cdossier_cv_publication_title_tl ,
    venue   .tl_set:N = \l__cdossier_cv_publication_venue_tl ,
    date    .tl_set:N = \l__cdossier_cv_publication_date_tl ,
    doi     .tl_set:N = \l__cdossier_cv_publication_doi_tl ,
    url     .tl_set:N = \l__cdossier_cv_publication_url_tl ,
    note    .tl_set:N = \l__cdossier_cv_publication_note_tl ,
    unknown .code:n =
      { \msg_error:nnx { careerdossier-cv } { unknown-publication-key } { \l_keys_key_str } } ,
  }

\cs_new_protected:Npn \__cdossier_cv_publication_clear:
  {
    \tl_clear:N \l__cdossier_cv_publication_authors_tl
    \tl_clear:N \l__cdossier_cv_publication_title_tl
    \tl_clear:N \l__cdossier_cv_publication_venue_tl
    \tl_clear:N \l__cdossier_cv_publication_date_tl
    \tl_clear:N \l__cdossier_cv_publication_doi_tl
    \tl_clear:N \l__cdossier_cv_publication_url_tl
    \tl_clear:N \l__cdossier_cv_publication_note_tl
  }

\cs_new_protected:Npn \__cdossier_cv_publication_trim:
  {
    \tl_trim_spaces:N \l__cdossier_cv_publication_authors_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_title_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_venue_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_date_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_doi_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_url_tl
    \tl_trim_spaces:N \l__cdossier_cv_publication_note_tl
  }

%% Normalize a DOI or fallback URL target while leaving the displayed value
%% unchanged. A DOI may be a bare identifier, doi.org path, or complete URL. A
%% bare identifier may carry a leading lower-case `doi:' prefix, which is
%% dropped with any space after it before the resolver is added: left in, it
%% gives an address that resolves to no DOI. l3regex matches a character by its
%% code, so the user's catcode-12 colon matches the pattern's letter one.
%%
%% The resolver itself, and the catcode of the colon it inserts, belong to
%% careerdossier-links: see \__cdossier_links_resolve:Nn there.
\regex_const:Nn \c__cdossier_cv_publication_doi_prefix_regex { \A doi: \s* }

%% The value is checked first by careerdossier-links, which owns the rule that
%% a link value holds text, not markup; a value that fails is typeset unlinked.
%% The same check rewrites `\$' to the raw `$', so the shown value is read back
%% from it and the target copied from that.
\cs_new_protected:Npn \__cdossier_cv_publication_link:nn #1#2
  {
    \tl_set:Nn \l__cdossier_cv_publication_shown_tl {#2}
    \__cdossier_links_value_if_text:NnTF \l__cdossier_cv_publication_shown_tl
      { publication~ \str_if_eq:nnTF {#1} { DOI } { 'doi' } { 'url' } ~ value }
      { \__cdossier_cv_publication_href:n {#1} }
      { #1:\nobreakspace \tl_use:N \l__cdossier_cv_publication_shown_tl }
  }
\cs_new_protected:Npn \__cdossier_cv_publication_href:n #1
  {
    \tl_set_eq:NN \l__cdossier_cv_publication_target_tl
      \l__cdossier_cv_publication_shown_tl
    \str_if_eq:nnT {#1} { DOI }
      {
        \regex_replace_once:NnN \c__cdossier_cv_publication_doi_prefix_regex
          { } \l__cdossier_cv_publication_target_tl
      }
    %% Whether the target already carries a scheme is careerdossier-links'
    %% rule, not this class's. A fallback URL is then normalized exactly as
    %% \CDossierLink is; a DOI takes the resolver instead of the bare scheme.
    \str_if_eq:nnTF {#1} { DOI }
      {
        \__cdossier_links_target_if_scheme:NF
          \l__cdossier_cv_publication_target_tl
          {
            \__cdossier_links_resolve:Nn
              \l__cdossier_cv_publication_target_tl { doi.org/ }
          }
      }
      { \__cdossier_links_scheme:N \l__cdossier_cv_publication_target_tl }
    %% careerdossier-links builds the link. It rewrites a raw `#' in the target
    %% and the shown value, and leaves the link plain under `medium=screen',
    %% since the visible text is the identifier itself.
    \__cdossier_links_link:nVV { #1:\nobreakspace }
      \l__cdossier_cv_publication_target_tl
      \l__cdossier_cv_publication_shown_tl
  }

%% The period that closes a value is added only when the value does not already
%% end in `.', `?', or `!'. Closing braces after the mark are looked through, so
%% a value ending `\emph{Why?}' counts as ending in `?'. The test reads the
%% value as written, so a mark produced by a macro at the end of a value is not
%% seen and the period is still added.
\regex_const:Nn \c__cdossier_cv_publication_stop_regex { [\.\?\!] \cE.* \Z }
\tl_new:N \l__cdossier_cv_publication_last_tl

\cs_new_protected:Npn \__cdossier_cv_publication_period:N #1
  { \regex_match:NVF \c__cdossier_cv_publication_stop_regex #1 { . } }

\cs_new_protected:Npn \__cdossier_cv_publication_render:
  {
    \item
    \tl_use:N \l__cdossier_cv_publication_authors_tl
    \__cdossier_cv_publication_period:N \l__cdossier_cv_publication_authors_tl
    \space
    \emph { \tl_use:N \l__cdossier_cv_publication_title_tl }
    \__cdossier_cv_publication_period:N \l__cdossier_cv_publication_title_tl
    \seq_clear:N \l__cdossier_cv_publication_details_seq
    \tl_if_blank:VF \l__cdossier_cv_publication_venue_tl
      {
        \seq_put_right:NV \l__cdossier_cv_publication_details_seq
          \l__cdossier_cv_publication_venue_tl
      }
    \tl_if_blank:VF \l__cdossier_cv_publication_date_tl
      {
        \seq_put_right:NV \l__cdossier_cv_publication_details_seq
          \l__cdossier_cv_publication_date_tl
      }
    \seq_if_empty:NF \l__cdossier_cv_publication_details_seq
      {
        \space \seq_use:Nn \l__cdossier_cv_publication_details_seq { ,~ }
        \seq_get_right:NN \l__cdossier_cv_publication_details_seq
          \l__cdossier_cv_publication_last_tl
        \__cdossier_cv_publication_period:N \l__cdossier_cv_publication_last_tl
      }
    \tl_if_blank:VF \l__cdossier_cv_publication_note_tl
      {
        \space \tl_use:N \l__cdossier_cv_publication_note_tl
        \__cdossier_cv_publication_period:N \l__cdossier_cv_publication_note_tl
      }
    %% DOI wins when both identifiers are present; URL is the fallback.
    \tl_if_blank:VTF \l__cdossier_cv_publication_doi_tl
      {
        \tl_if_blank:VF \l__cdossier_cv_publication_url_tl
          {
            \space
            \exp_args:NnV \__cdossier_cv_publication_link:nn { URL }
              \l__cdossier_cv_publication_url_tl
          }
      }
      {
        \space
        \exp_args:NnV \__cdossier_cv_publication_link:nn { DOI }
          \l__cdossier_cv_publication_doi_tl
      }
  }

%% The numbered list takes the same two paths as CDossierItemize, for the same
%% two reasons: LaTeX Lab's emulation cannot accept enumitem's `*', and it
%% places the closing edge from the block template's own keys, which
%% \__cdossier_components_tagged_list_begin:nn names.
%%
%% The label box is as wide as the widest label the list prints, on both paths.
%% enumitem's `*' would size it from the first label alone, and set every label
%% from `10)' on in the margin. The last label is known only once the list has
%% ended, so each list records it in the auxiliary file under a per-list serial
%% and reads it back on the next run. A list that ends with a different width
%% from the one it was set with warns that another run is needed; the warning
%% compares widths, not counts, so a list of nine or fewer never asks for one.
%%
%% The label is written out here and not derived from the `label' key below,
%% because that key is a template for every item and this is one rendered
%% instance of it.
%%
%% The record must be written to the aux at once, with \iow_now:Ne: a deferred
%% \write leaves a node in the list, where it blocks the closing edge's
%% \addvspace and joins the last item's paragraph. Like LaTeX's own aux writes
%% it is skipped under \nofiles, where the aux is never opened.
%%
%% \cdossier@cv@setpublast takes the LaTeX2e `@' name form because the
%% auxiliary file calls it, and it is read with `@' a letter and `_' and `:'
%% not.
\cs_new_protected:Npn \cdossier@cv@setpublast #1#2
  { \cs_gset:cpn { cdossier@cv@publast@ #1 } {#2} }

\dim_new:N \l__cdossier_cv_publication_label_width_dim
\dim_new:N \l__cdossier_cv_publication_label_final_dim
\int_new:N \g__cdossier_cv_publications_id_int
\int_new:N \l__cdossier_cv_publications_offset_int
\int_new:N \l__cdossier_cv_publications_last_int

\msg_new:nnn { careerdossier-cv } { publication-label-rerun }
  {
    Publication~list~label~widths~need~another~run:~
    rerun~LaTeX~to~settle~the~label~box.
  }

%% #1: the dimension to set; #2: the last label number. The labels run from
%% the one after the list's offset to #2, and at least the first is measured.
\cs_new_protected:Npn \__cdossier_cv_publications_label_width:Nn #1#2
  {
    \dim_zero:N #1
    \int_step_inline:nnn
      { \l__cdossier_cv_publications_offset_int + 1 }
      { \int_max:nn {#2} { \l__cdossier_cv_publications_offset_int + 1 } }
      {
        \hbox_set:Nn \l_tmpa_box { \textbf { ##1 ) } }
        \dim_set:Nn #1 { \dim_max:nn {#1} { \box_wd:N \l_tmpa_box } }
      }
  }

%% The carry is seeded onto `enumi' after \begin{enumerate} and not through
%% enumitem's `start' or `resume' key: the tagged branch below is LaTeX Lab's
%% key emulation, which may not implement them. \begin{enumerate} has already
%% zeroed the counter by the time the seed lands. `enumi' is named outright
%% because this list is a top-level CV construct; inside another LaTeX list,
%% an undocumented shape, `continue' would seed the wrong counter.
\NewDocumentEnvironment { CDossierPublications } { O{} }
  {
    \bool_set_true:N \l__cdossier_cv_publications_active_bool
    \tl_set:Nn \l__cdossier_cv_publications_numbering_tl { restart }
    \keys_set:nn { cdossier / publications } {#1}
    \int_zero:N \l__cdossier_cv_publications_offset_int
    \tl_if_eq:NnT \l__cdossier_cv_publications_numbering_tl { continue }
      {
        \int_set_eq:NN \l__cdossier_cv_publications_offset_int
          \g__cdossier_cv_publications_carry_int
      }
    \int_gincr:N \g__cdossier_cv_publications_id_int
    \cs_if_exist:cTF
      { cdossier@cv@publast@ \int_use:N \g__cdossier_cv_publications_id_int }
      {
        \int_set:Nn \l__cdossier_cv_publications_last_int
          {
            \use:c
              { cdossier@cv@publast@ \int_use:N \g__cdossier_cv_publications_id_int }
          }
      }
      { \int_zero:N \l__cdossier_cv_publications_last_int }
    \__cdossier_cv_publications_label_width:Nn
      \l__cdossier_cv_publication_label_width_dim
      { \l__cdossier_cv_publications_last_int }
    \tag_if_active:TF
      {
        \__cdossier_components_tagged_list_begin:nn { enumerate }
          {
            label      = \textbf { \arabic*) } ,
            leftmargin =
              \dim_eval:n
                {
                  \l__cdossier_cv_publication_label_width_dim
                  + \CDossierListLabelSep
                } ,
            labelwidth = \l__cdossier_cv_publication_label_width_dim ,
            labelsep   = \CDossierListLabelSep ,
            itemsep    = \CDossierRecordItemSepSkip ,
            parsep     = 0pt ,
          }
      }
      {
        \begin { enumerate }
          [
            label      = \textbf { \arabic*) } ,
            leftmargin =
              \dim_eval:n
                {
                  \l__cdossier_cv_publication_label_width_dim
                  + \CDossierListLabelSep
                } ,
            labelwidth = \l__cdossier_cv_publication_label_width_dim ,
            labelsep   = \CDossierListLabelSep ,
            topsep     = \CDossierRecordListEdgeAboveSkip ,
            itemsep    = \CDossierRecordItemSepSkip ,
            parsep     = 0pt ,
            partopsep  = 0pt ,
          ]
      }
    \tl_if_eq:NnT \l__cdossier_cv_publications_numbering_tl { continue }
      { \int_gset_eq:NN \c@enumi \g__cdossier_cv_publications_carry_int }
  }
  {
    %% Read before \end{enumerate}: the counter is stepped inside the list's
    %% group, and this is the last number the list actually labeled.
    \int_gset_eq:NN \g__cdossier_cv_publications_carry_int \c@enumi
    \__cdossier_cv_publications_label_width:Nn
      \l__cdossier_cv_publication_label_final_dim { \c@enumi }
    \dim_compare:nNnF
      { \l__cdossier_cv_publication_label_final_dim }
      = { \l__cdossier_cv_publication_label_width_dim }
      { \msg_warning:nn { careerdossier-cv } { publication-label-rerun } }
    \legacy_if:nT { @filesw }
      {
        \iow_now:Ne \@auxout
          {
            \token_to_str:N \cdossier@cv@setpublast
              { \int_use:N \g__cdossier_cv_publications_id_int }
              { \int_use:N \c@enumi }
          }
      }
    \__cdossier_components_listedge_after:
    \end { enumerate }
    \bool_set_false:N \l__cdossier_cv_publications_active_bool
  }

\NewDocumentCommand \CDossierPublication { m }
  {
    \bool_if:NTF \l__cdossier_cv_publications_active_bool
      {
        \__cdossier_cv_publication_clear:
        \keys_set:nn { cdossier / publication } {#1}
        \__cdossier_cv_publication_trim:
        \tl_if_blank:VT \l__cdossier_cv_publication_authors_tl
          {
            \msg_error:nnn { careerdossier-cv }
              { publication-missing-field } { authors }
          }
        \tl_if_blank:VT \l__cdossier_cv_publication_title_tl
          {
            \msg_error:nnn { careerdossier-cv }
              { publication-missing-field } { title }
          }
        \__cdossier_cv_publication_render:
      }
      { \msg_error:nn { careerdossier-cv } { publication-outside-list } }
  }

\endinput
