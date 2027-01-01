MAIN ?= main

.PHONY: watch-tex build-tex watch-typst sync-overleaf clean

# Realtime LaTeX loop — aux files go to tmpfs (/tmp/latexmk-aux), zero SSD churn
watch-tex:
	latexmk -pvc -pdf -view=none $(MAIN).tex

build-tex:
	latexmk -pdf $(MAIN).tex

# Realtime Typst loop (<20ms incremental compile)
watch-typst:
	typst watch $(MAIN).typ

# Pull + rebase + push to Overleaf Git bridge (add remote once: git remote add overleaf https://git.overleaf.com/<id>)
sync-overleaf:
	git pull --rebase overleaf master && git push overleaf HEAD:master

clean:
	rm -rf /tmp/latexmk-aux $(MAIN).synctex.gz
