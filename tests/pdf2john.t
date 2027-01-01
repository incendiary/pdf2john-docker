#!/usr/bin/env perl
# Behaviour tests for pdf2john.pl on small PDF files built here.
use strict;
use warnings;
use FindBin qw($Bin);
use File::Temp qw(tempdir);
use Test::More;

my $script = "$Bin/../pdf2john.pl";
my $dir = tempdir(CLEANUP => 1);
chdir $dir or die "chdir: $!";

sub spit {
    my ($name, $data) = @_;
    open my $fh, '>:raw', $name or die "$name: $!";
    print $fh $data;
    close $fh;
}

sub slurp {
    open my $fh, '<:raw', $_[0] or die "$_[0]: $!";
    local $/;
    return scalar <$fh>;
}

# returns (exit status, stdout, stderr)
sub run {
    open my $out, '>&', \*STDOUT or die;
    open my $err, '>&', \*STDERR or die;
    open STDOUT, '>', 'run.out' or die;
    open STDERR, '>', 'run.err' or die;
    my $status = system($^X, $script, @_) >> 8;
    open STDOUT, '>&', $out or die;
    open STDERR, '>&', $err or die;
    return ($status, slurp('run.out'), slurp('run.err'));
}

my $id = '<000102030405060708090a0b0c0d0e0f>';
my $keys = '/O <' . ('11' x 32) . '> /U <' . ('22' x 32) . '>';
my $r3 = "<< /Filter /Standard /V 2 /R 3 /Length 128 /P -4 $keys >>";
my $hash = '$pdf$2*3*128*-4*1*16*000102030405060708090a0b0c0d0e0f*32*'
    . ('22' x 32) . '*32*' . ('11' x 32);

# Object 3 is the Encrypt dictionary; extra objects start at number 4.
sub pdf {
    my %o = (encrypt => $r3, id => $id, extra => [], @_);
    my @obj = ('<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [] /Count 0 >>',
               $o{encrypt} || 'null', @{$o{extra}});
    my ($pdf, @off) = ("%PDF-1.6\n");
    for my $n (1 .. @obj) {
        push @off, length $pdf;
        $pdf .= "$n 0 obj\n$obj[$n-1]\nendobj\n";
    }
    my $xref = length $pdf;
    $pdf .= 'xref' . "\n0 " . (@obj + 1) . "\n0000000000 65535 f \n";
    $pdf .= sprintf("%010d 00000 n \n", $_) for @off;
    my $trailer = '/Size ' . (@obj + 1) . ' /Root 1 0 R';
    $trailer .= ' /Encrypt 3 0 R' if $o{encrypt};
    my $ids = $o{ids} // (defined $o{id} ? "[$o{id} $o{id}]" : undef);
    $trailer .= " /ID $ids" if defined $ids;
    return "${pdf}trailer\n<< $trailer >>\nstartxref\n$xref\n%%EOF\n";
}

sub hash_ok {
    my ($name, $data, $want, $what) = @_;
    spit($name, $data);
    my ($status, $out, $err) = run($name);
    is($out, "$name:$want\n", "$what: hash") or diag($err);
    is($status, 0, "$what: exit status");
}

hash_ok('good.pdf', pdf(), $hash, 'plain R3 file');

{
    spit('stdin.pdf', pdf());
    open my $in, '<&', \*STDIN or die;
    open STDIN, '<', 'stdin.pdf' or die;
    my ($status, $out) = run('-');
    open STDIN, '<&', $in or die;
    is($out, "-:$hash\n", 'reads standard input');
}

# A file name is only ever a name, whatever characters it contains.
{
    my $name = 'x.pdf;echo HI >marker;#|';
    hash_ok($name, pdf(), $hash, 'name with shell characters');
    ok(!-e 'marker', 'name is not run as a command');
}

# Failures give no output, a message on stderr, and a non-zero exit status.
{
    mkdir 'folder';
    my %bad = (
        'text.pdf'      => "not a pdf\n",
        'empty.pdf'     => '',
        'truncated.pdf' => substr(pdf(), 0, 120),
        'plain.pdf'     => pdf(encrypt => undef),
    );
    spit($_, $bad{$_}) for keys %bad;
    for my $name ((sort keys %bad), 'missing.pdf', 'folder') {
        my ($status, $out, $err) = run($name);
        is($out, '', "$name: nothing on stdout");
        is($status, 1, "$name: exit status");
        like($err, qr/\Q$name\E/, "$name: message names the file");
    }

    my ($status, $out) = run('text.pdf', 'good.pdf');
    is($out, "good.pdf:$hash\n", 'a bad file does not spoil the next line');
    is($status, 1, 'one bad file fails the run');
}

# The document ID may be stored as its own object.
hash_ok('indirect-id.pdf', pdf(id => '4 0 R', extra => [$id]), $hash, 'indirect document ID');
hash_ok('indirect-id-array.pdf', pdf(ids => '4 0 R', extra => ["[$id $id]"]), $hash,
        'indirect ID array');
# No ID is the same as an empty one; an ID that cannot be read is an error.
(my $no_id = $hash) =~ s/\*16\*[0-9a-f]{32}\*/*0**/;
hash_ok('no-id.pdf', pdf(id => undef), $no_id, 'no document ID');
hash_ok('null-id.pdf', pdf(ids => 'null'), $no_id, 'null document ID');
hash_ok('empty-id.pdf', pdf(ids => '[]'), $no_id, 'empty ID array');
{
    spit('bad-id.pdf', pdf(id => '9 0 R'));
    my ($status, $out, $err) = run('bad-id.pdf');
    is($out, '', 'unreadable document ID: no hash');
    is($status, 1, 'unreadable document ID: exit status');
    like($err, qr/document ID/, 'unreadable document ID: message');
}

# /Length may be left out of AES files; the handler version then fixes it.
{
    my $aes = "<< /Filter /Standard /V 4 /R 4 /P -4 $keys "
        . '/CF << /StdCF << /CFM /AESV2 >> >> /StmF /StdCF /StrF /StdCF >>';
    (my $with = $aes) =~ s{/P -4}{/Length 128 /P -4};
    (my $want = $hash) =~ s/\$pdf\$2\*3\*128\*-4\*/\$pdf\$4*4*128*-4*/;
    hash_ok('aes-length.pdf', pdf(encrypt => $with), $want, 'AES-128 with /Length');
    hash_ok('aes-no-length.pdf', pdf(encrypt => $aes), $want, 'AES-128 without /Length');
}

done_testing;
