// Gives every drawing program of the game to Apple's own OpenGL ES, as the iPhone does, and prints what it refuses.
#import <Foundation/Foundation.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES3/gl.h>
static GLuint make(GLenum kind, NSString *path, NSMutableString *out) {
  NSString *s = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
  const char *c = s.UTF8String; GLuint sh = glCreateShader(kind); glShaderSource(sh, 1, &c, NULL); glCompileShader(sh);
  GLint ok = 0; glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
  if (!ok) { char l[4000] = {0}; glGetShaderInfoLog(sh, 3999, NULL, l); [out appendFormat:@"  %@: %s\n", path.pathExtension, l]; }
  return sh;
}
int main(int argc, char **argv) { @autoreleasepool {
  EAGLContext *x = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES3];
  if (!x || ![EAGLContext setCurrentContext:x]) { printf("no context\n"); return 1; }
  GLint a=0,b=0,c=0,d=0; glGetIntegerv(GL_MAX_VARYING_VECTORS,&a); glGetIntegerv(GL_MAX_VARYING_COMPONENTS,&b); glGetIntegerv(GL_MAX_TEXTURE_IMAGE_UNITS,&c); glGetIntegerv(GL_MAX_VERTEX_TEXTURE_IMAGE_UNITS,&d);
  printf("%s | %s | varying vectors %d, components %d, pictures %d, in vertex %d\n", glGetString(GL_RENDERER), glGetString(GL_VERSION), a,b,c,d);
  NSString *dir = @(argv[1]); int bad = 0, n = 0;
  for (NSString *f in [[NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil] sortedArrayUsingSelector:@selector(compare:)]) {
    if (![f hasSuffix:@".vert"]) continue;
    NSString *p = [[dir stringByAppendingPathComponent:f] stringByDeletingPathExtension]; NSMutableString *out = [NSMutableString string];
    NSDate *t = [NSDate date]; GLuint g = glCreateProgram();
    glAttachShader(g, make(GL_VERTEX_SHADER, [p stringByAppendingString:@".vert"], out)); glAttachShader(g, make(GL_FRAGMENT_SHADER, [p stringByAppendingString:@".frag"], out));
    glLinkProgram(g); GLint ok = 0, act = 0; glGetProgramiv(g, GL_LINK_STATUS, &ok); glGetProgramiv(g, GL_ACTIVE_UNIFORMS, &act);
    if (!ok) { char l[4000] = {0}; glGetProgramInfoLog(g, 3999, NULL, l); [out appendFormat:@"  link: %s\n", l]; bad++; }
    printf("%s %s %.1f s, %d uniforms\n%s", p.lastPathComponent.UTF8String, ok ? "ok" : "REFUSED", -t.timeIntervalSinceNow, act, out.UTF8String); fflush(stdout); n++; glDeleteProgram(g);
  }
  printf("%d programs, %d refused\n", n, bad); return 0; } }
