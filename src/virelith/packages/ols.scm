;;; ols — Odin Language Server.
;;;
;;; Upstream publishes immutable, versioned Linux builds (dev-2026-11) for
;;; x86_64 and aarch64 that bundle the server, odinfmt and the builtin
;;; symbol data.  The binaries are built against glibc and need patching;
;;; use Nonguix's binary build system for the interpreter/RUNPATH.
;;;
;;; Runtime: ols shells out to `odin check' and reads ODIN_ROOT to resolve
;;; the core collection, so the launchers pin both ODIN_ROOT and PATH to
;;; the virelith odin package.  OLS_BUILTIN_FOLDER points at the bundled
;;; builtin/ tree (upstream otherwise expects it next to the binary; both
;;; are satisfied here).

(define-module (virelith packages ols)
  #:use-module (gnu packages base)       ;glibc
  #:use-module (gnu packages bash)       ;bash-minimal
  #:use-module (gnu packages compression) ;unzip
  #:use-module (guix gexp)
  #:use-module (guix download)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (ice-9 match)
  #:use-module (nonguix build-system binary)
  #:use-module (virelith packages odin)
  #:export (ols))

(define %ols-version "dev-2026-11")

(define (ols-arch system)
  (match system
    ("x86_64-linux" "x86_64")
    ("aarch64-linux" "arm64")
    (other (error "ols: unsupported system" other))))

(define-public ols
  (package
    (name "ols")
    (version %ols-version)
    (source
     (origin
       (method url-fetch)
       (uri (string-append
             "https://github.com/DanielGavin/ols/releases/download/"
             version "/ols-"
             (ols-arch (or (%current-system) (%current-target-system)))
             "-unknown-linux-gnu.zip"))
       (sha256
        (base32
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux"
            "1lnp6s9qwymf3lw4wd31c4xbhkv5848yh726j22s1sxs0087f0vm")
           ("aarch64-linux"
            "0qdvj9vp5wwzb0y21hx47s4gxvf88n4ks85l6irh80pm5kpqirld"))))))
    (build-system binary-build-system)
    (arguments
     (list
      #:patchelf-plan
      #~'(("ols" ("glibc"))
          ("odinfmt" ("glibc")))
      #:install-plan
      #~'(("ols" "lib/ols/ols")
          ("odinfmt" "lib/ols/odinfmt")
          ("builtin" "lib/ols/builtin"))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'normalize-release-names
            (lambda _
              ;; The standard unpack phase chdirs into `builtin', the only
              ;; directory at the archive root; step back to the source root
              ;; before renaming the two top-level binaries.
              (chdir "..")
              ;; The archive names the binaries with their target triple;
              ;; normalize them for the patchelf plan and install plan.
              (let ((arch #$(ols-arch
                             (or (%current-system) (%current-target-system)))))
                (rename-file (string-append "ols-" arch "-unknown-linux-gnu")
                             "ols")
                (rename-file (string-append "odinfmt-" arch
                                            "-unknown-linux-gnu")
                             "odinfmt"))))
          (add-after 'install 'install-launchers
            (lambda* (#:key inputs outputs #:allow-other-keys)
              (let* ((out (assoc-ref outputs "out"))
                     (bin (string-append out "/bin"))
                     (odin-root (string-append (assoc-ref inputs "odin")
                                               "/lib/odin"))
                     (odin-bin (string-append (assoc-ref inputs "odin")
                                              "/bin"))
                     (builtin (string-append out "/lib/ols/builtin")))
                (define (make-launcher name binary)
                  (let ((path (string-append bin "/" name)))
                    (call-with-output-file path
                      (lambda (port)
                        (format port "#!~a~%"
                                #$(file-append bash-minimal "/bin/sh"))
                        (format port
                                "ODIN_ROOT='~a'; export ODIN_ROOT~%"
                                odin-root)
                        (format port
                                "OLS_BUILTIN_FOLDER='~a'; export OLS_BUILTIN_FOLDER~%"
                                builtin)
                        ;; `odin check` is resolved through PATH; the odin
                        ;; launcher in turn exposes clang/binutils.
                        (format port
                                "PATH='~a:'\"$PATH\"; export PATH~%"
                                odin-bin)
                        (format port "exec '~a' \"$@\"~%" binary)))
                    (chmod path #o555)))
                (mkdir-p bin)
                (make-launcher "ols" (string-append out "/lib/ols/ols"))
                (make-launcher "odinfmt"
                               (string-append out "/lib/ols/odinfmt"))))))))
    (native-inputs
     (list unzip))
    (inputs
     (list glibc odin))
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (home-page "https://github.com/DanielGavin/ols")
    (synopsis "Language server for the Odin programming language")
    (description
     "ols is a language server for Odin, providing completion, go-to
definition, signature help, semantic tokens, formatting and diagnostics for
LSP-capable editors.  This package installs the official Linux release
together with @command{odinfmt} and the builtin symbol data, and points the
launchers at the Virelith Odin compiler for @command{odin check}.")
    (license license:expat)))
