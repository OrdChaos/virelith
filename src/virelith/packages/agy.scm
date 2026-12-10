;;; agy — Google Antigravity CLI.
;;;
;;; The Antigravity CLI is a Go-based terminal coding agent (the successor to
;;; the Gemini CLI).  Google distributes it as an immutable, versioned flat
;;; native build: a single dynamically-linked ELF named `antigravity' inside a
;;; per-version GCS tarball.  The official bootstrapper
;;; (https://antigravity.google/cli/install.sh) resolves the platform manifest
;;; from an auto-updater endpoint and installs the binary as `agy'.
;;;
;;; Only the glibc interpreter/RPATH need patching (the binary links libc,
;;; libm, libdl, librt, libpthread and libresolv only), so Nonguix's binary
;;; build system is used.  The tarball's `antigravity' is installed as
;;; @code{bin/agy}.
;;;
;;; The version string and the execution id move together: the tarball lives at
;;; /antigravity-cli/<version>-<execution-id>/<arch>/cli_linux_*.tar.gz.

(define-module (virelith packages agy)
  #:use-module (gnu packages base)       ;glibc
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (ice-9 match)
  #:use-module (nonguix build-system binary)
  #:use-module (nonguix licenses)        ;nonfree
  #:export (agy))

(define %agy-version "1.5.27")
(define %agy-execution-id "6126849739325440")

(define (agy-platform-parts system)
  ;; Map a Guix system to the GCS directory and tarball-name components.
  (match system
    ("x86_64-linux" '("x64" "x64"))
    ("aarch64-linux" '("arm" "arm64"))
    (other (error "agy: unsupported system" other))))

(define-public agy
  (package
    (name "agy")
    (version %agy-version)
    (source
     (origin
       (method url-fetch)
       (uri
        (let ((parts (agy-platform-parts
                      (or (%current-system) (%current-target-system)))))
          (string-append
           "https://storage.googleapis.com/antigravity-public/antigravity-cli/"
           %agy-version "-" %agy-execution-id
           "/linux-" (car parts)
           "/cli_linux_" (cadr parts) ".tar.gz")))
       (sha256
        (base32
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux"
            "1li26klr7mnnirlzgcfmfp308yn6nbxvq4lynbjy9z38rsqvjrbj")
           ("aarch64-linux"
            "0kg59ba0nhkz1amjsm57yw1m9p3v3dpdrl0fahhm4iqkv32bfj5x"))))))
    (build-system binary-build-system)
    (arguments
     (list
       ;; The flat build is a single dynamically-linked ELF; patch its glibc
       ;; interpreter/RPATH and install it under the CLI's public name.
       #:patchelf-plan #~'(("antigravity" ("glibc")))
       #:install-plan #~'(("antigravity" "bin/agy"))))
    (inputs
     (list glibc))
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (home-page "https://antigravity.google/")
    (synopsis "Google Antigravity terminal coding agent")
    (description
     "The Antigravity CLI (@command{agy}) is Google's terminal coding agent.
It plans and edits code, runs shell commands, and works with Gemini models,
with its own plugin, permission and headless-execution model.  This package
installs the official Linux flat native build.")
    (license (nonfree "https://antigravity.google/"))))
