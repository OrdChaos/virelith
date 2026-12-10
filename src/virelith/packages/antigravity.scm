;;; Antigravity desktop application for Virelith.
;;;
;;; Google's Antigravity desktop app is a proprietary Electron/Chromium
;;; application.  The official Linux build is a versioned GCS tarball
;;; (Antigravity.tar.gz) carrying an Antigravity-x64/ prefix with the
;;; `antigravity' launcher, bundled Electron runtime, resources/ and locales/.
;;;
;;; It is packaged with Nonguix's chromium-binary-build-system, the same
;;; infrastructure Virelith uses for VS Code: the runtime input set is injected
;;; and the binary is patched/wrapped with the Wayland hint and RPATH to the
;;; bundled libraries.  All desktop integration (MIME, autostart, persistence)
;;; is left to the config layer.
;;;
;;; The version string and execution id move together: the tarball lives at
;;; /antigravity-hub/<version>-<execution-id>/linux-<arch>/Antigravity.tar.gz.

(define-module (virelith packages antigravity)
  #:use-module (gnu packages)
  #:use-module (gnu packages base)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages gtk)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix build-system trivial)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (nonguix build-system chromium-binary)
  #:use-module (nonguix licenses)         ;nonfree
  #:use-module (ice-9 match))

;; Bump VERSION/SHA256 together when updating the package.
(define %antigravity-version "2.34.0")
(define %antigravity-execution-id "5887025308631040")

(define (antigravity-arch-dir system)
  (match system
    ("x86_64-linux" "x64")
    ("aarch64-linux" "arm")
    (other (error "antigravity: unsupported system" other))))

(define-public antigravity
  (package
    (name "antigravity")
    (version %antigravity-version)
    (source
     (origin
       (method url-fetch)
       (uri
        (string-append
         "https://storage.googleapis.com/antigravity-public/antigravity-hub/"
         %antigravity-version "-" %antigravity-execution-id
         "/linux-" (antigravity-arch-dir
                    (or (%current-system) (%current-target-system)))
         "/Antigravity.tar.gz"))
       (file-name (string-append name "-" version ".tar.gz"))
       (sha256
        (base32
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux"
            "1nrnk23cxndh34d1jfx5lrv14sy6xsf9x8w54581mxlydkw6i327")
           ("aarch64-linux"
            "0rhq7h3d5flxssbhlr2gxv1azrzkkw8i29cjwxqhapkr1kjirwwi"))))))
    (build-system chromium-binary-build-system)
    (arguments
     (list
       ;; The wrapped binary and bundled libs fail the runpath validation,
       ;; same trade-off as vscode in nonguix.
       #:validate-runpath? #f
       ;; ~200MB artifact; do not advertise substitutes we cannot provide.
       #:substitutable? #f
       ;; Patch the ELF at Antigravity-x64/antigravity: RPATH gets the build
       ;; inputs' /lib plus $out/opt/antigravity/Antigravity-x64 for the
       ;; bundled libraries (libffmpeg.so, libvk_swiftshader.so, ...).
       #:wrapper-plan
       #~'(("opt/antigravity/Antigravity-x64/antigravity"
            (("out" "/opt/antigravity/Antigravity-x64"))))
       #:phases
       #~(modify-phases %standard-phases
           (replace 'unpack
             (lambda* (#:key source #:allow-other-keys)
               ;; The official tarball carries an Antigravity-x64/ prefix.
               (mkdir-p "opt/antigravity")
               (invoke "tar" "-xvf" source "-C" "opt/antigravity")))
           (add-before 'install-wrapper 'install-entrypoint
             (lambda _
               (let* ((bin (string-append #$output "/bin")))
                 (delete-file (string-append #$output "/environment-variables"))
                 (mkdir-p bin)
                 (symlink (string-append #$output
                                         "/opt/antigravity/Antigravity-x64/"
                                         "antigravity")
                          (string-append bin "/antigravity")))))
           (add-after 'install-entrypoint 'install-resources
             (lambda _
               (let* ((apps (string-append #$output "/share/applications")))
                 (mkdir-p apps)
                 (make-desktop-entry-file
                  (string-append apps "/" #$name ".desktop")
                  #:name "Google Antigravity"
                  #:generic-name "AI Coding Agent"
                  #:exec (string-append #$output "/bin/antigravity")
                  #:type "Application"
                  #:categories '("Development" "Utility")
                  #:startup-notify #t
                  #:startup-w-m-class "Antigravity")))))))
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (native-inputs
     (list tar))
    (home-page "https://antigravity.google/")
    (synopsis "Google Antigravity desktop application")
    (description
     "Google Antigravity is an agentic coding environment.  The desktop
application bundles a Chromium runtime and provides the full Antigravity
workspace, including planning, code editing, terminal execution and review.
This package installs the official Linux build.")
    (license (nonfree "https://antigravity.google/"))))
