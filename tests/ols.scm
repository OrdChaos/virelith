;;; Offline unit tests for (virelith packages ols).
;;;
;;; Run:  guix repl -L src tests/ols.scm
;;;
;;; Pure record/static assertions: no downloads, no lowering, no build.

(use-modules (srfi srfi-64)
             (nonguix build-system binary)
             (guix download)
             (guix packages)
             (virelith packages ols))

(test-runner-current (test-runner-simple))

(test-begin "ols")

(test-equal "package version" "dev-2026-11" (package-version ols))
(test-assert "binary build system"
  (eq? binary-build-system (package-build-system ols)))
(test-assert "release archive is version-pinned"
  (let ((uri (origin-uri (package-source ols))))
    (and (string? uri)
         (string-contains uri
                          "DanielGavin/ols/releases/download/dev-2026-11/")
         (string-contains uri "unknown-linux-gnu.zip"))))
(test-assert "patches both shipped executables"
  (let ((plan (object->string
               (let loop ((args (package-arguments ols)))
                 (cond ((null? args) #f)
                       ((and (keyword? (car args))
                             (eq? (keyword->symbol (car args)) 'patchelf-plan))
                        (cadr args))
                       (else (loop (cdr args))))))))
    (and (string-contains plan "ols")
         (string-contains plan "odinfmt"))))
(test-assert "launchers pin ODIN_ROOT and the builtin tree"
  (let ((args (object->string (package-arguments ols))))
    (and (string-contains args "ODIN_ROOT")
         (string-contains args "OLS_BUILTIN_FOLDER")
         (string-contains args "install-launchers"))))
(test-equal "both Linux release architectures are supported"
  '("x86_64-linux" "aarch64-linux")
  (package-supported-systems ols))

(test-end "ols")
