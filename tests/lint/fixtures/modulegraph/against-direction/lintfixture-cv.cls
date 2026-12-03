% lintfixture-cv.cls — tests/lint/run-module-graph.sh, tree against-direction/: correct; its sibling carries the defect.
% Lint input only; never compiled.
%% Offers: none
%% Reads: \@auxout
\ProvidesExplClass{lintfixture-cv}{2026-12-03}{0.0.0}{lint fixture}
\RequirePackage { careerdossier-base }
\iow_now:Nn \@auxout { \__cdossier_base_get:n { x } } % naming \__cdossier_links_hidden: here is no use
