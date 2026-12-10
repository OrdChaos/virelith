;;; Offline unit tests for (virelith packages camoufox).
;;;
;;; Run:  guix repl -L src tests/camoufox.scm
;;;
;;; Pure record/static assertions: no downloads, no lowering, no build.

(use-modules (srfi srfi-64)
             (guix build-system copy)
             (guix download)
             (guix packages)
             (virelith packages camoufox))

(test-runner-current (test-runner-simple))

(test-begin "camoufox")

(test-equal "package version" "159.0-beta.43" (package-version camoufox))
(test-assert "copy build system"
  (eq? copy-build-system (package-build-system camoufox)))
(test-assert "release archive is version-pinned"
  (let ((uri (origin-uri (package-source camoufox))))
    (and (string? uri)
         (string-contains uri
                          "daijro/camoufox/releases/download/v159.0-beta.43/")
         (string-contains uri "camoufox-159.0-beta.43-lin.")
         (string-suffix? ".zip" uri))))
(test-assert "patches the shipped executables"
  (let ((args (object->string (package-arguments camoufox))))
    (and (string-contains args "patch-binaries")
         (string-contains args "camoufox-bin")
         (string-contains args "set-interpreter"))))
(test-assert "installs a camoufox launcher"
  (let ((args (object->string (package-arguments camoufox))))
    (and (string-contains args "install-launcher")
         (string-contains args "LD_LIBRARY_PATH")
         (string-contains args "camoufox-bin"))))
(test-equal "both Linux release architectures are supported"
  '("x86_64-linux" "aarch64-linux")
  (package-supported-systems camoufox))

(test-end "camoufox")
