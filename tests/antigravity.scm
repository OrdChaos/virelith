;;; Offline unit tests for (virelith packages antigravity).
;;;
;;; Run:  guix repl -L src tests/antigravity.scm
;;;
;;; Pure record/static assertions: no downloads, no lowering, no build.

(use-modules (srfi srfi-64)
             (nonguix build-system chromium-binary)
             (guix download)
             (guix packages)
             (virelith packages antigravity))

(test-runner-current (test-runner-simple))

(test-begin "antigravity")

(test-equal "package version" "2.42.0" (package-version antigravity))
(test-assert "chromium-binary build system"
  (eq? chromium-binary-build-system (package-build-system antigravity)))
(test-assert "release archive is version-pinned"
  (let ((uri (origin-uri (package-source antigravity))))
    (and (string? uri)
         (string-contains uri
                          "antigravity-public/antigravity-hub/2.42.0-")
         (string-suffix? "Antigravity.tar.gz" uri))))
(test-assert "wraps the antigravity launcher"
  (let ((args (object->string (package-arguments antigravity))))
    (and (string-contains args "wrapper-plan")
         (string-contains args "Antigravity-x64/antigravity-app"))))
(test-assert "installs a bin/antigravity entry point"
  (let ((args (object->string (package-arguments antigravity))))
    (and (string-contains args "install-entrypoint")
         (string-contains args "install-resources"))))

(test-end "antigravity")
