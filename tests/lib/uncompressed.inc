% uncompressed.inc — turns PDF compression off, for the fixtures whose runner
% searches the PDF file as text.
%
% The default build packs the catalog and the link annotations into compressed
% object streams, where a text search finds nothing whether or not the entry is
% there. \relax ends each number, so TeX does not read on for more digits.
\pdfvariable compresslevel=0\relax
\pdfvariable objcompresslevel=0\relax
