;;; Odin for Virelith.
;;;
;;; The Odin compiler is distributed as a self-contained, statically linked
;;; release archive per architecture.  The archive carries the compiler plus
;;; the base/core/vendor package trees it needs at compile time; ODIN_ROOT
;;; points at that tree.  A small launcher pins ODIN_ROOT and puts clang and
;;; binutils on PATH, because the compiler shells out to clang for linking.
;;;
;;; The release tags (dev-YYYY-MM) are immutable and the assets keep the
;;; tag in their name, so VERSION/SHA256 move together.

(define-module (virelith packages odin)
  #:use-module (gnu packages base)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages llvm)
  #:use-module (guix build-system copy)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (ice-9 match)
  #:export (odin))

(define %odin-version "dev-2026-12")

(define-public odin
  (package
    (name "odin")
    (version %odin-version)
    (source
     (origin
       (method url-fetch)
       (uri
        (string-append
         "https://github.com/odin-lang/Odin/releases/download/"
         version
         "/odin-linux-"
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux" "amd64")
           ("aarch64-linux" "arm64")
           (system (error "odin: unsupported system" system)))
         "-"
         version
         ".tar.gz"))
       (sha256
        (base32
         (match (or (%current-system) (%current-target-system))
           ("x86_64-linux"
            "00gc3yqhjihrm4y79lbzbk1abp1xayd8aarmj9vq41dz5ar88sms")
           ("aarch64-linux"
            "0dfr0vqiiv1z4vg2f03b0h3z5a4s4qgz929kpb4rbc1l4a2bwmak"))))))
    (build-system copy-build-system)
    (arguments
     (list
      ;; The compiler is a 130+ MiB self-contained binary; stripping it is
      ;; not required and the embedded runtime data is best left untouched.
      #:strip-binaries? #f
      ;; vendor/ ships prebuilt Raylib libraries for multiple platforms
      ;; (including an aarch64 one) with their own FHS dependencies; Odin
      ;; links against them only when a package asks for raylib.
      #:validate-runpath? #f
      #:install-plan #~'(("odin" "lib/odin"))
      #:phases
      #~(modify-phases %standard-phases
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              ;; Flatten the release's versioned top-level directory.
              (mkdir "odin")
              (invoke "tar" "xzf" source "-C" "odin" "--strip-components=1")))
          (add-after 'install 'install-launcher
            (lambda* (#:key inputs #:allow-other-keys)
              (let* ((out #$output)
                     (bin (string-append out "/bin"))
                     (odin (string-append out "/lib/odin/odin"))
                     (clang (assoc-ref inputs "clang"))
                     (binutils (assoc-ref inputs "binutils")))
                (mkdir-p bin)
                (call-with-output-file (string-append bin "/odin")
                  (lambda (port)
                    ;; Odin finds base/core/vendor below ODIN_ROOT.
                    (format port "#!~a~%"
                            #$(file-append bash-minimal "/bin/sh"))
                    (format port "ODIN_ROOT='~a/lib/odin'; export ODIN_ROOT~%"
                            out)
                    ;; odin build/link shells out to clang, which needs ld/as.
                    (format port
                            "PATH='~a/bin:~a/bin:'\"$PATH\"; export PATH~%"
                            clang binutils)
                    (format port "exec '~a' \"$@\"~%" odin)))
                (chmod (string-append bin "/odin") #o555))))
          (add-before 'install-license-files 'expose-license
            (lambda _
              ;; The release keeps LICENSE inside the flattened tree; expose
              ;; it at the build root so the standard license phase finds it.
              (copy-file "odin/LICENSE" "LICENSE"))))))
    (native-inputs
     (list tar))
    (inputs
     (list bash-minimal
           binutils
           clang))
    (supported-systems '("x86_64-linux" "aarch64-linux"))
    (home-page "https://odin-lang.org")
    (synopsis "Data-oriented programming language and compiler")
    (description
     "Odin is a general-purpose programming language with a focus on
simplicity, performance and data-oriented design.  This package installs the
official Linux release together with the base/core/vendor package trees and a
launcher that exposes clang for linking.")
    (license license:zlib)))
