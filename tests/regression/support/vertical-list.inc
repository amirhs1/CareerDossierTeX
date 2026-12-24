% vertical-list.inc — shared probes that read the vertical list in \box9.
%
% Input it in the preamble, before \START, so that its file name never enters
% the capture window. Set \box9 to a \vbox, then call a probe with a label:
%
%   \cdossiertestNodes   the node sequence: `P<n>' a penalty, `g' a run of
%                        glue, `H' a box, `R' a rule, else the node's type.
%                        Glue widths are left out, so a retune moves nothing.
%   \cdossiertestList    every node, each glue with its subtype and its width
%                        in points to two decimals.
%   \cdossiertestBreaks  the number of legal breakpoints: glue after a
%                        non-discardable node, and each penalty below 10000.
%
% The two `whatsit' nodes at a list's closing edge are the auxiliary-file
% writes of the list's item count and edge line counts.
\makeatletter
\newcommand\cdossiertestNodes[1]{%
  \TYPE{#1 nodes = \directlua{
    local t = {}
    local lastglue = false
    for n in node.traverse(tex.box[9].list) do
      if n.id == node.id("penalty") then
        table.insert(t, "P" .. n.penalty) lastglue = false
      elseif n.id == node.id("glue") then
        if not lastglue then table.insert(t, "g") end
        lastglue = true
      elseif n.id == node.id("hlist") then
        table.insert(t, "H") lastglue = false
      elseif n.id == node.id("rule") then
        table.insert(t, "R") lastglue = false
      else
        table.insert(t, node.type(n.id)) lastglue = false
      end
    end
    tex.sprint(table.concat(t, " "))
  }}%
}
%% Widths are rounded in arithmetic, not with string.format: a format string
%% needs a percent sign, which TeX would read as a comment.
\newcommand\cdossiertestList[1]{%
  \TYPE{#1 list = \directlua{
    local t = {}
    for n in node.traverse(tex.box[9].list) do
      if n.id == node.id("glue") then
        local pt = math.floor(n.width / 655.36 + 0.5) / 100
        local kind = node.subtypes("glue")[n.subtype] or "userskip"
        table.insert(t, kind .. ":" .. tostring(pt) .. "pt")
      elseif n.id == node.id("penalty") then
        table.insert(t, "penalty:" .. n.penalty)
      elseif n.id == node.id("hlist") then
        table.insert(t, "box")
      elseif n.id == node.id("rule") then
        table.insert(t, "rule")
      else
        table.insert(t, node.type(n.id))
      end
    end
    tex.sprint(table.concat(t, " "))
  }}%
}
\newcommand\cdossiertestBreaks[1]{%
  \TYPE{#1 legal-breakpoints = \directlua{
    local legal = 0
    local prev = nil
    for n in node.traverse(tex.box[9].list) do
      if n.id == node.id("glue") then
        if prev ~= nil
           and prev.id ~= node.id("glue")
           and prev.id ~= node.id("penalty")
           and prev.id ~= node.id("kern") then
          legal = legal + 1
        end
      elseif n.id == node.id("penalty") then
        if n.penalty < 10000 then legal = legal + 1 end
      end
      prev = n
    end
    tex.sprint(legal)
  }}%
}
\makeatother
