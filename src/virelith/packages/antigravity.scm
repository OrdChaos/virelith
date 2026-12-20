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
(define %antigravity-version "2.42.0")
(define %antigravity-execution-id "6194469217894400")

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
            "1cl7i6zpr0nj0vn0alypimpqimk2bgr187nqvn20aqpmp9jn6rrx")
           ("aarch64-linux"
            "0xciv14xan28zs1fy3fpwc9ms5yr196rdw40y1fmpidfpnxhh4hc"))))))
    (build-system chromium-binary-build-system)
    (arguments
     (list
       ;; The wrapped binary and bundled libs fail the runpath validation,
       ;; same trade-off as vscode in nonguix.
       #:validate-runpath? #f
       ;; ~200MB artifact; do not advertise substitutes we cannot provide.
       #:substitutable? #f
       ;; Patch the ELF at Antigravity-x64/antigravity-app: RPATH gets the build
       ;; inputs' /lib plus $out/opt/antigravity/Antigravity-x64 for the
       ;; bundled libraries (libffmpeg.so, libvk_swiftshader.so, ...).
       #:wrapper-plan
       #~'(("opt/antigravity/Antigravity-x64/antigravity-app"
            (("out" "/opt/antigravity/Antigravity-x64"))))
       #:phases
       #~(modify-phases %standard-phases
           (replace 'unpack
             (lambda* (#:key source #:allow-other-keys)
               ;; The official tarball carries an Antigravity-x64/ prefix.
               (mkdir-p "opt/antigravity")
               (invoke "tar" "-xvf" source "-C" "opt/antigravity")))
           (add-after 'patchelf 'patch-language-server
             (lambda* (#:key inputs #:allow-other-keys)
               ;; The bundled TypeScript language server is a separate ELF
               ;; that still carries the FHS interpreter; the main process
               ;; spawns it on startup, so an unpatched copy dies with
               ;; "spawn ... ENOENT".  Give it the same glibc interpreter
               ;; the wrapper-plan binaries get.
               (let ((patchelf (string-append
                                (assoc-ref inputs "patchelf") "/bin/patchelf"))
                     (libc (assoc-ref inputs "libc")))
                 (invoke patchelf "--set-interpreter"
                         (car (find-files libc "ld-linux.*\\.so"))
                         "opt/antigravity/Antigravity-x64/resources/bin/language_server"))))
           (add-before 'install-wrapper 'install-entrypoint
             (lambda _
               (let* ((bin (string-append #$output "/bin")))
                 (delete-file (string-append #$output "/environment-variables"))
                 (mkdir-p bin)
                 (symlink (string-append #$output
                                         "/opt/antigravity/Antigravity-x64/"
                                         "antigravity-app")
                          (string-append bin "/antigravity")))))
           (add-after 'install-entrypoint 'install-icon
             (lambda* (#:key outputs #:allow-other-keys)
               ;; The launcher icon ships only as icon.png inside app.asar.
               ;; Read the asar header offsets with od/dd and extract the
               ;; PNG, then install it as a themed icon so the desktop
               ;; entry has a picture.
               (let* ((out (assoc-ref outputs "out"))
                      (asar (string-append
                             out "/opt/antigravity/Antigravity-x64/"
                             "resources/app.asar"))
                      (icon (string-append
                             out "/share/icons/hicolor/512x512/apps/"
                             "antigravity.png")))
                 (mkdir-p (dirname icon))
                 (invoke "bash" "-c"
                         (string-append
                          "set -e; "
                          "s3=$(od -A n -t u4 -j 8 -N 4 '" asar "' | tr -d ' '); "
                          "jsonlen=$(od -A n -t u4 -j 12 -N 4 '" asar "' | tr -d ' '); "
                          "data_start=$((12 + s3)); "
                          "entry=$(dd if='" asar "' bs=1 skip=16 count=$jsonlen "
                          "status=none | grep -ao "
                          "'\"icon.png\":{\"size\":[0-9]*,\"offset\":\"[0-9]*\"' | head -1); "
                          "size=$(echo \"$entry\" | sed 's/.*\"size\":\\([0-9]*\\).*/\\1/'); "
                          "offset=$(echo \"$entry\" | sed 's/.*\"offset\":\"\\([0-9]*\\)\".*/\\1/'); "
                          "dd if='" asar "' bs=1 skip=$((data_start + offset)) count=$size "
                          "of='" icon "' status=none; "
                          "test -s '" icon "'")))))
           (add-after 'install-icon 'install-resources
             (lambda _
               (let* ((apps (string-append #$output "/share/applications")))
                 (mkdir-p apps)
                 (make-desktop-entry-file
                  (string-append apps "/" #$name ".desktop")
                  #:name "Google Antigravity"
                  #:generic-name "AI Coding Agent"
                  #:exec (string-append #$output "/bin/antigravity")
                  #:icon "antigravity"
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
