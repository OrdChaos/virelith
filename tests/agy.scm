;;; Offline unit tests for (virelith packages agy).
;;;
;;; Run:  guix repl -L src tests/agy.scm
;;;
;;; Pure record/static assertions: no downloads, no lowering, no build.

(use-modules (srfi srfi-64)
             (nonguix build-system binary)
             (guix download)
             (guix packages)
             (virelith packages agy))

(test-runner-current (test-runner-simple))

(test-begin "agy")

(test-equal "package version" "1.5.27" (package-version agy))
(test-assert "binary build system"
  (eq? binary-build-system (package-build-system agy)))
(test-assert "release archive is version-pinned"
  (let ((uri (origin-uri (package-source agy))))
    (and (string? uri)
         (string-contains uri
                          "antigravity-public/antigravity-cli/1.5.27-")
         (string-contains uri "cli_linux_")
         (string-suffix? ".tar.gz" uri))))
(test-assert "patches the shipped binary"
  (let ((args (object->string (package-arguments agy))))
    (and (string-contains args "patchelf-plan")
         (string-contains args "antigravity"))))
(test-assert "installs the binary under the public name"
  (let ((args (object->string (package-arguments agy))))
    (and (string-contains args "install-plan")
         (string-contains args "bin/agy"))))
(test-equal "both Linux release architectures are supported"
  '("x86_64-linux" "aarch64-linux")
  (package-supported-systems agy))

(test-end "agy")
