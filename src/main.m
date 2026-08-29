#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/ES2/gl.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/EAGLDrawable.h>

#define LOG(...) NSLog(@"[NativeExample] " __VA_ARGS__)

static GLuint load_shader(GLenum type, NSString *name)
{
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"glsl"];
    NSString *src = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    if (src == nil)
    {
        LOG(@"error opening %@.glsl", name);
        return 0;
    }

    const GLchar *csrc = [src UTF8String];
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &csrc, NULL);
    glCompileShader(s);

    GLint ok = 0;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok)
    {
        GLchar buf[512];
        glGetShaderInfoLog(s, sizeof buf, NULL, buf);
        LOG(@"shader %@ error: %s", name, buf);
    }
    return s;
}

@interface GLView : UIView
@end

@implementation GLView
{
    EAGLContext *_ctx;
    CADisplayLink *_link;
    GLuint _fbo;
    GLuint _rbo;
    GLuint _program;
    GLuint _buffer;
    GLint _width;
    GLint _height;
}

+ (Class)layerClass
{
    return [CAEAGLLayer class];
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self == nil)
    {
        return nil;
    }

    self.contentScaleFactor = [UIScreen mainScreen].nativeScale;

    CAEAGLLayer *layer = (CAEAGLLayer *)self.layer;
    layer.opaque = YES;
    layer.drawableProperties = @{
        kEAGLDrawablePropertyRetainedBacking: @NO,
        kEAGLDrawablePropertyColorFormat: kEAGLColorFormatRGBA8,
    };

    _ctx = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES2];
    [EAGLContext setCurrentContext:_ctx];

    glGenFramebuffers(1, &_fbo);
    glGenRenderbuffers(1, &_rbo);

    LOG(@"GL_VENDOR = %s", glGetString(GL_VENDOR));
    LOG(@"GL_RENDERER = %s", glGetString(GL_RENDERER));
    LOG(@"GL_VERSION = %s", glGetString(GL_VERSION));

    GLuint v = load_shader(GL_VERTEX_SHADER, @"vertex");
    GLuint f = load_shader(GL_FRAGMENT_SHADER, @"fragment");

    GLuint p = glCreateProgram();
    glAttachShader(p, v);
    glAttachShader(p, f);

    glBindAttribLocation(p, 0, "vPosition");
    glBindAttribLocation(p, 1, "vColor");
    glLinkProgram(p);

    glDeleteShader(v);
    glDeleteShader(f);

    const float buf[] =
    {
         0.0f,  0.5f, 1.f, 0.f, 0.f,
        -0.5f, -0.5f, 0.f, 1.f, 0.f,
         0.5f, -0.5f, 0.f, 0.f, 1.f,
    };

    GLuint b;
    glGenBuffers(1, &b);
    glBindBuffer(GL_ARRAY_BUFFER, b);
    glBufferData(GL_ARRAY_BUFFER, sizeof buf, buf, GL_STATIC_DRAW);

    _program = p;
    _buffer = b;

    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(draw_frame)];
    [_link addToRunLoop:[NSRunLoop currentRunLoop] forMode:NSRunLoopCommonModes];

    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    [EAGLContext setCurrentContext:_ctx];

    glBindRenderbuffer(GL_RENDERBUFFER, _rbo);
    [_ctx renderbufferStorage:GL_RENDERBUFFER fromDrawable:(CAEAGLLayer *)self.layer];
    glGetRenderbufferParameteriv(GL_RENDERBUFFER, GL_RENDERBUFFER_WIDTH, &_width);
    glGetRenderbufferParameteriv(GL_RENDERBUFFER, GL_RENDERBUFFER_HEIGHT, &_height);

    glBindFramebuffer(GL_FRAMEBUFFER, _fbo);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, _rbo);

    LOG(@"surface = (%d, %d)", _width, _height);
}

- (void)draw_frame
{
    [EAGLContext setCurrentContext:_ctx];

    glBindFramebuffer(GL_FRAMEBUFFER, _fbo);
    glViewport(0, 0, _width, _height);

    glClearColor(0.258824f, 0.258824f, 0.435294f, 1);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);

    glUseProgram(_program);

    glBindBuffer(GL_ARRAY_BUFFER, _buffer);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, (2 + 3) * sizeof(float), NULL);
    glVertexAttribPointer(1, 3, GL_FLOAT, GL_FALSE, (2 + 3) * sizeof(float), (void *)(2 * sizeof(float)));
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);

    glDrawArrays(GL_TRIANGLES, 0, 3);

    glBindRenderbuffer(GL_RENDERBUFFER, _rbo);
    [_ctx presentRenderbuffer:GL_RENDERBUFFER];
}

@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options
{
    LOG(@"---");

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    UIViewController *vc = [UIViewController new];
    vc.view = [[GLView alloc] initWithFrame:self.window.bounds];

    self.window.rootViewController = vc;
    [self.window makeKeyAndVisible];

    return YES;
}

@end

int main(int argc, char *argv[])
{
    @autoreleasepool
    {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
