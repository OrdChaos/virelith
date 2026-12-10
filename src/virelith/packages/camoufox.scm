;;; Camoufox for Virelith.
;;;
;;; Camoufox is a stealth Firefox fork built for browser automation and AI
;;; agents.  Upstream publishes an immutable, versioned Linux release as a zip
;;; carrying the Firefox distribution layout at its root: the `camoufox-bin'
;;; binary, `camoufox' launcher, libxul.so and the other Gecko libraries,
;;; omni.ja, browser/defaults, the bundled uBlock Origin add-on under
;;; addons/UBO/ and the spoofed font bundle under fonts/.
;;;
;;; It is a prebuilt binary distribution, so the package patches the
;;; interpreter of the shipped executables (they carry the FHS
;;; /lib64/ld-linux-x86-64.so.2 interpreter) and wraps the launcher with the
;;; GTK/X11/ALSA/GLib runtime the Gecko libraries link against.  Runtime
;;; integration (profiles, automation drivers) is left to the config layer.

(define-module (virelith packages camoufox)
  #:use-module (gnu packages base)        ;glibc
  #:use-module (gnu packages bash)        ;bash-minimal
  #:use-module (gnu packages compression) ;unzip
  #:use-module (gnu packages elf)         ;patchelf
  #:use-module (gnu packages fontutils)   ;fontconfig, freetype
  #:use-module (gnu packages gcc)         ;gcc
  #:use-module (gnu packages glib)        ;glib, dbus
  #:use-module (gnu packages gtk)         ;gtk+, pango, cairo, gdk-pixbuf, at-spi2-core
  #:use-module (gnu packages linux)       ;alsa-lib
  #:use-module (gnu packages xorg)        ;libx11, libxcb, ...
  #:use-module (guix build-system copy)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (ice-9 match)
  #:export (camoufox))

(define %camoufox-version "159.0-beta.43")

(define (camoufox-arch system)
  (match system
    ("x86_64-linux" "x86_64")
    ("aarch64-linux" "arm64")
    (other (error "camoufox: unsupported system" other))))

(define-public camoufox
  (package
    (name "camoufox")
    (version %camoufox-version)
    (source
     (origin
       (method url-fetch)
       (uri
        (string-append
         "https://github.com/daijro/camoufox/releases/download/v"
         version "/camoufox-" version "-lin."
         (camoufox-arch (or (%current-system) (%current-target-system)))
         ".zip"))
       (sha256
        (base32
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux"
            "1chcj5zizhqbj2g7b25q0wk6l0s5b5bkg2r92xx6j2vkgcrzy5ck")
           ("aarch64-linux"
            "05hcj2hwsbhyzynv7hn2xbqhq95yawiay39080j8qf48msjwnmsb"))))))
    (build-system copy-build-system)
    (arguments
     (list
       ;; The Firefox distribution tree carries its own stripped, partially
       ;; self-referential lib/ (libxul.so and friends resolve each other via
       ;; LD_LIBRARY_PATH at launch), so skip re-stripping and runpath checks.
       #:strip-binaries? #f
       #:validate-runpath? #f
       #:install-plan #~'()
       #:phases
       #~(modify-phases %standard-phases
           (replace 'unpack
             (lambda* (#:key source #:allow-other-keys)
               ;; The release zip carries the Firefox dist layout at its root.
               (invoke #$(file-append unzip "/bin/unzip") "-q" source)))
           (add-after 'unpack 'patch-binaries
             (lambda* (#:key inputs #:allow-other-keys)
               (let* ((glibc (assoc-ref inputs "glibc"))
                      (gcc-lib (string-append
                                (assoc-ref inputs "gcc") "/lib"))
                      (interp (car (find-files glibc "ld-linux.*\\.so")))
                      (patchelf-bin (string-append
                                     (assoc-ref inputs "patchelf")
                                     "/bin/patchelf"))
                      (rpath (string-append glibc "/lib:" gcc-lib
                                            ":$ORIGIN")))
                 ;; The browser and its helper executables carry the FHS
                 ;; interpreter; the Gecko libraries resolve the rest through
                 ;; LD_LIBRARY_PATH at launch.
                 (for-each
                  (lambda (file)
                    (invoke patchelf-bin "--set-interpreter" interp
                            "--set-rpath" rpath file))
                  (append (find-files "." "^camoufox-bin$")
                          (find-files "." "^(gfxtest|updater)$"))))))
           (replace 'install
             (lambda* (#:key outputs #:allow-other-keys)
               (copy-recursively
                "."
                (string-append (assoc-ref outputs "out") "/lib/camoufox"))))
           (add-after 'install 'install-launcher
             (lambda* (#:key inputs outputs #:allow-other-keys)
               (let* ((out (assoc-ref outputs "out"))
                      (bin (string-append out "/bin"))
                      (root (string-append out "/lib/camoufox"))
                      ;; The Gecko libraries link against the GTK/X11/GLib/
                      ;; ALSA runtime and the GCC C++ runtime; expose every
                      ;; input's /lib (plus the bundled tree) at launch.
                      (ld-libs
                       (cons root
                             (filter file-exists?
                                     (map (lambda (entry)
                                            (string-append (cdr entry) "/lib"))
                                          inputs)))))
                 (mkdir-p bin)
                 (call-with-output-file (string-append bin "/camoufox")
                   (lambda (port)
                     (format port "#!~a~%"
                             #$(file-append bash-minimal "/bin/sh"))
                     (format port "LD_LIBRARY_PATH=~s; export LD_LIBRARY_PATH~%"
                             (string-join ld-libs ":"))
                     (format port "exec '~a/camoufox-bin' \"$@\"~%" root)))
                 (chmod (string-append bin "/camoufox") #o555)))))))
    (native-inputs
     (list unzip))
    (inputs
     (list alsa-lib
           at-spi2-core
           bash-minimal
           cairo
           dbus
           fontconfig
           freetype
           gdk-pixbuf
           glib
           `(,gcc "lib")
           glibc
           gtk+
           libx11
           libxcb
           libxcomposite
           libxcursor
           libxdamage
           libxext
           libxfixes
           libxi
           libxrandr
           libxrender
           pango
           patchelf))
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (home-page "https://camoufox.com")
    (synopsis "Stealth Firefox fork for browser automation")
    (description
     "Camoufox is an anti-detect Firefox build for web scraping and AI agents.
It ships a hardened, fingerprinted browser with a bundled uBlock Origin add-on
and a spoofed font bundle.  This package installs the official Linux release
together with a @command{camoufox} launcher.")
    (license license:mpl2.0)))
