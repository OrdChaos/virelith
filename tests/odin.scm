;;; Offline unit tests for (virelith packages odin).
;;;
;;; Run:  guix repl -L src tests/odin.scm
;;;
;;; Pure record/static assertions: no downloads, no lowering, no build.

(use-modules (srfi srfi-64)
             (guix build-system copy)
             (guix download)
             (guix packages)
             (virelith packages odin))

(test-runner-current (test-runner-simple))

(test-begin "odin")

(test-equal "package version" "dev-2026-12" (package-version odin))
(test-assert "copy build system"
  (eq? copy-build-system (package-build-system odin)))
(test-assert "release tarball is version-pinned"
  (let ((uri (origin-uri (package-source odin))))
    (and (string? uri)
         (string-contains uri
                          "odin-lang/Odin/releases/download/dev-2026-12/")
         (string-contains uri "odin-linux-")
         (string-contains uri ".tar.gz"))))
(test-assert "both Linux release architectures are supported"
  (equal? '("x86_64-linux" "aarch64-linux")
          (package-supported-systems odin)))
(test-assert "installs the compiler tree and a launcher"
  (let ((args (object->string (package-arguments odin))))
    (and (string-contains args "lib/odin")
         (string-contains args "install-launcher")
         (string-contains args "ODIN_ROOT"))))

(test-end "odin")
