;;; Offline unit tests for (virelith packages wayfreeze).
;;;
;;; Run:  guix repl -L src tests/wayfreeze.scm

(use-modules (srfi srfi-64)
             (guix build-system cargo)
             (guix git-download)
             (guix packages)
             (virelith packages wayfreeze)
             (virelith packages wayfreeze-crates))

(define (input-names package)
  (map car (package-inputs package)))

(test-begin "wayfreeze")

(test-equal "package name" "wayfreeze" (package-name wayfreeze))
(test-equal "pinned release version" "0.2.1" (package-version wayfreeze))
(test-equal "pinned release commit"
  "59ac913ebb71920992c52dc1002535b733994397"
  (git-reference-commit (origin-uri (package-source wayfreeze))))
(test-assert "cargo build system"
  (eq? cargo-build-system (package-build-system wayfreeze)))
(test-assert "Cargo closure is present"
  (> (length (wayfreeze-cargo-inputs 'wayfreeze)) 60))
(test-assert "Wayland runtime inputs are present"
  (let ((inputs (input-names wayfreeze)))
    (and (member "wayland" inputs)
         (member "libxkbcommon" inputs))))

(test-end "wayfreeze")
