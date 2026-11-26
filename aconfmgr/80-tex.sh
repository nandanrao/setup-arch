# TeX Live from the Arch repos (split by TeX Live collection).
# fontsextra is ~1.8 GB but holds libertine, roboto, ccicons, mweights and Fira
# (metropolis beamer theme). binextra has latexmk and texcount.

AddPackage biber # A Unicode-capable BibTeX replacement for biblatex users
AddPackage texlive-basic # TeX Live - Essential programs and files
AddPackage texlive-bibtexextra # TeX Live - BibTeX styles and biblatex
AddPackage texlive-binextra # TeX Live - Auxiliary programs (latexmk, texcount)
AddPackage texlive-fontsextra # TeX Live - All other fonts
AddPackage texlive-fontsrecommended # TeX Live - Recommended fonts
AddPackage texlive-latex # TeX Live - LaTeX fundamental packages
AddPackage texlive-latexextra # TeX Live - Extra LaTeX packages (enumitem, metropolis, textpos, xstring, ...)
AddPackage texlive-latexrecommended # TeX Live - LaTeX recommended packages
AddPackage texlive-luatex # TeX Live - LuaTeX packages
AddPackage texlive-mathscience # TeX Live - Mathematics and science packages (siunitx, ...)
AddPackage texlive-pictures # TeX Live - Graphics: pgf, TikZ, pgfplots
AddPackage texlive-xetex # TeX Live - XeTeX and packages
CopyFile /etc/texmf/web2c/updmap.cfg
