
// The graphics trial: once a second, the whole app's memory as iOS counts it (phys_footprint, pictures included), for the
// trial's card. The engine's own count leaves different things out in the two ways of drawing, so it can't compare them.
#include <mach/mach.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <string>
#include <thread>
static struct MemWatch {
	MemWatch() {
		std::thread([] {
			const char *home = getenv("HOME");
			if (!home) {
				return;
			}
			const std::string to = std::string(home) + "/Documents/app_mem.txt", tmp = to + ".new";
			for (;;) {
				task_vm_info_data_t i;
				mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
				if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n) == KERN_SUCCESS) {
					if (FILE *f = fopen(tmp.c_str(), "w")) {
						fprintf(f, "%d", (int)(i.phys_footprint / 1048576));
						fclose(f);
						rename(tmp.c_str(), to.c_str());
					}
				}
				sleep(1);
			}
		}).detach();
	}
} mem_watch;
