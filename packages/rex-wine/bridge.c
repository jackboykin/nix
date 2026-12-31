#include <winsock2.h>
#include <windows.h>
#include <sddl.h>
#include <stdio.h>

static struct { ADDRESS_FAMILY family; char path[108]; } address = {AF_UNIX, ""};

struct link { HANDLE pipe; SOCKET socket; };

static void die(const char *what)
{
	fprintf(stderr, "rex-bridge: %s: error %lu\n", what, GetLastError());
	exit(1);
}

static OVERLAPPED begin(void)
{
	OVERLAPPED o = {0};
	o.hEvent = CreateEventW(NULL, TRUE, FALSE, NULL);
	return o;
}

static int finish(HANDLE pipe, BOOL started, OVERLAPPED *o)
{
	DWORD n = 0;
	BOOL ok = (started || GetLastError() == ERROR_IO_PENDING) && GetOverlappedResult(pipe, o, &n, TRUE);
	CloseHandle(o->hEvent);
	return ok ? (int)n : -1;
}

static DWORD WINAPI to_app(void *arg)
{
	struct link *l = arg;
	char buf[65536];
	int n, w;
	while ((n = recv(l->socket, buf, sizeof buf, 0)) > 0)
		for (char *p = buf; n > 0; p += w, n -= w) {
			OVERLAPPED o = begin();
			w = finish(l->pipe, WriteFile(l->pipe, p, n, NULL, &o), &o);
			if (w <= 0) goto out;
		}
	FlushFileBuffers(l->pipe);
out:
	DisconnectNamedPipe(l->pipe);
	return 0;
}

static DWORD WINAPI serve(void *arg)
{
	struct link l = {arg, socket(AF_UNIX, SOCK_STREAM, 0)};
	char buf[65536];
	int n, w;
	if (connect(l.socket, (struct sockaddr *)&address, sizeof address) == 0) {
		HANDLE other = CreateThread(NULL, 0, to_app, &l, 0, NULL);
		for (;;) {
			OVERLAPPED o = begin();
			n = finish(l.pipe, ReadFile(l.pipe, buf, sizeof buf, NULL, &o), &o);
			if (n <= 0) break;
			for (char *p = buf; n > 0; p += w, n -= w)
				if ((w = send(l.socket, p, n, 0)) <= 0) goto out;
		}
out:
		shutdown(l.socket, SD_BOTH);
		WaitForSingleObject(other, INFINITE);
		CloseHandle(other);
	}
	closesocket(l.socket);
	CloseHandle(l.pipe);
	return 0;
}

int main(int argc, char **argv)
{
	WSADATA wsa;
	HANDLE token;
	BYTE info[256];
	DWORD size;
	char *sid, name[256], rights[400];
	SECURITY_ATTRIBUTES mine = {sizeof mine, NULL, FALSE};

	if (argc != 2 || strlen(argv[1]) >= sizeof address.path) return 2;
	strcpy(address.path, argv[1]);
	if (WSAStartup(MAKEWORD(2, 2), &wsa)) die("winsock");

	if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token) ||
	    !GetTokenInformation(token, TokenUser, info, sizeof info, &size) ||
	    !ConvertSidToStringSidA(((TOKEN_USER *)info)->User.Sid, &sid))
		die("sid");
	snprintf(name, sizeof name, "\\\\.\\pipe\\rex-%s", sid);
	snprintf(rights, sizeof rights, "O:%sD:P(A;;GA;;;%s)", sid, sid);
	if (!ConvertStringSecurityDescriptorToSecurityDescriptorA(
		    rights, SDDL_REVISION_1, &mine.lpSecurityDescriptor, NULL))
		die("rights");

	for (int served = 0;; served++) {
		HANDLE pipe = CreateNamedPipeA(name, PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED,
			PIPE_TYPE_BYTE | PIPE_REJECT_REMOTE_CLIENTS, PIPE_UNLIMITED_INSTANCES,
			65536, 65536, 0, &mine);
		if (pipe == INVALID_HANDLE_VALUE) die("pipe");
		if (!served) {
			puts("ready");
			fflush(stdout);
		}
		OVERLAPPED o = begin();
		BOOL started = ConnectNamedPipe(pipe, &o);
		if (!started && GetLastError() == ERROR_PIPE_CONNECTED)
			CloseHandle(o.hEvent);
		else if (finish(pipe, started, &o) < 0) {
			CloseHandle(pipe);
			continue;
		}
		CloseHandle(CreateThread(NULL, 0, serve, pipe, 0, NULL));
	}
}
