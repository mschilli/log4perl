###########################################
# Test Suite for Log::Log4perl::Resurrector
# Mike Schilli, 2007 (m@perlmeister.com)
###########################################

BEGIN { 
    if($ENV{INTERNAL_DEBUG}) {
        require Log::Log4perl::InternalDebug;
        Log::Log4perl::InternalDebug->enable();
    }
}

use strict;
use Test::More;
use Log::Log4perl qw(:easy);
use File::Temp qw(tempfile);

BEGIN {
    my $eg = "eg";
    $eg = "../eg" unless -d $eg;
    push @INC, $eg;
};

use Log::Log4perl::Resurrector;
use L4pResurrectable;

Log::Log4perl->init(\ <<'EOT');
  log4perl.logger = DEBUG, A1
  log4perl.appender.A1        = Log::Log4perl::Appender::TestBuffer
  log4perl.appender.A1.layout = Log::Log4perl::Layout::SimpleLayout
EOT

my $buffer = Log::Log4perl::Appender::TestBuffer->by_name("A1");

L4pResurrectable::foo();
is($buffer->buffer(), "DEBUG - foo was here\nINFO - bar was here\n", 
   "resurrected statement");

# The filter must keep all lines, including empty/whitespace-only lines.
for my $eol ("\n", "\r\n") {
    my ($fh, $name) = tempfile(UNLINK => 1);
    binmode $fh;
    my $source = join($eol, '# source', '', " \t",
        '    ###l4p DEBUG "one";', '',
        "\t###l4p INFO \"two\";", '###l4p WARN "three";',
        'my $literal = "###l4p";', '');
    print $fh $source;
    close $fh or die "close $name: $!";

    my $filtered = Log::Log4perl::Resurrector::resurrector_fh($name);
    my $actual = do { local $/; <$filtered> };
    close $filtered;
    my $expected = join($eol, '# source', '', " \t",
        ' DEBUG "one";', '',
        ' INFO "two";', ' WARN "three";',
        'my $literal = "###l4p";', '');
    # The implementation opens text handles; Windows normalizes CRLF.
    $expected =~ s/\r\n/\n/g if $^O eq 'MSWin32';
    is($actual, $expected, 'resurrection preserves preceding line breaks');
}

Log::Log4perl->init(\ <<'EOT');
  log4perl.logger = DEBUG, A1
  log4perl.appender.A1        = Log::Log4perl::Appender::TestBuffer
  log4perl.appender.A1.layout = Log::Log4perl::Layout::PatternLayout
  log4perl.appender.A1.layout.ConversionPattern = %L %m%n
EOT
$buffer = Log::Log4perl::Appender::TestBuffer->by_name("A1");
L4pResurrectable::foo();
is($buffer->buffer(), "9 foo was here\n12 bar was here\n",
    'resurrected logging uses original source line numbers');

done_testing;
