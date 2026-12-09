/* program-files.S - the files Lime's tool puts beside the program (the
 * manifest of its asset library, foxlite's shaders), as the zip
 * generate-cpp.sh makes, carried in the core's read-only data. The core's
 * disk serves them under /cne (cne-files.c). PROGRAM_FILES_ZIP is the zip's
 * path, given by link-core.sh. */
	.section .rodata
	.balign 16
	.global cne_program_files
cne_program_files:
	.incbin PROGRAM_FILES_ZIP
	.global cne_program_files_end
cne_program_files_end:
	.section .note.GNU-stack,"",@progbits
