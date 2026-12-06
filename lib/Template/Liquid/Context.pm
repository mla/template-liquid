package Template::Liquid::Context;
our $VERSION = '1.0.23';
require Template::Liquid::Utility;
require Template::Liquid::Error;
use strict;
use warnings;
use Scalar::Util;

# The most elements a range in a template may have: see "Numeric Ranges" in
# Template::Liquid::Tag::For.
our $MAX_RANGE = 1_000_000;

sub new {
    my ($class, %args) = @_;
    return bless {scopes   => [$args{assigns}],
                  template => $args{template},    # Required
                  errors   => []
    }, $class;
}

sub push {
    my ($s, $context) = @_;
    return
        raise Template::Liquid::Error {type     => 'Stack',
                                       template => $s->{template},
                                       message  => 'Cannot push new scope!'
        }
        if scalar @{$s->{'scopes'}} == 100;
    return push @{$s->{'scopes'}}, (defined $context ? $context : {});
}

sub pop {
    my ($s) = @_;
    return
        raise Template::Liquid::Error {type     => 'Stack',
                                       template => $s->{template},
                                       message  => 'Cannot pop scope!'
        }
        if scalar @{$s->{'scopes'}} == 1;
    return pop @{$s->{'scopes'}};
}

# The list Perl's .. gives, refused past $MAX_RANGE elements rather than
# allocated: (1..10000000000) would fill memory. A foreach over a range counts
# without building the list, by the same rules as .. itself.
sub _range {
    my ($s, $var, $first, $last) = @_;
    my @range;
    for my $item ($first .. $last) {
        CORE::push @range, $item;
        next if @range <= $MAX_RANGE;
        my $message = sprintf 'Range %s has more than %d elements', $var,
            $MAX_RANGE;
        raise Template::Liquid::Error {type     => 'Range',
                                       template => $s->{template},
                                       message  => $message,
                                       fatal    => 1
        };
    }
    return \@range;
}

sub stack {
    my ($s, $block) = @_;
    my $old_scope = $s->{scopes}[-1];
    $s->push();
    $s->merge($old_scope);
    my $result = $block->($s);
    $s->pop;
    return $result;
}

sub merge {
    my ($s, $new) = @_;
    return $s->{'scopes'}->[0] = __merge(reverse $s->{scopes}[-1], $new);
}

sub _merge {    # Deeply merges data structures
    my ($source, $target) = @_;
    my $return = $target;
    for (keys %$source) {
        if ('ARRAY' eq ref $target->{$_} &&
            ('ARRAY' eq ref $source->{$_} || !ref $source->{$_})) {
            @{$return->{$_}} = [@{$target->{$_}}, @{$source->{$_}}];
        }
        elsif ('HASH' eq ref $target->{$_} &&
               ('HASH' eq ref $source->{$_} || !ref $source->{$_})) {
            $return->{$_} = _merge($source->{$_}, $target->{$_});
        }
        else { $return->{$_} = $source->{$_}; }
    }
    return $return;
}
my $merge_precedent;

sub __merge {    # unless right is more interesting, this is a left-
    my $return = $_[1];    # precedent merge function
    $merge_precedent ||= {
        SCALAR => {SCALAR => sub { defined $_[0] ? $_[0] : $_[1] },
                   ARRAY  => sub { $_[1] },
                   HASH   => sub { $_[1] },
        },
        ARRAY => {
            SCALAR => sub {
                [@{$_[0]}, defined $_[1] ? $_[1] : ()];
            },
            ARRAY => sub { [@{$_[0]}] },
            HASH  => sub { [@{$_[0]}, values %{$_[1]}] },
        },
        HASH => {SCALAR => sub { $_[0] },
                 ARRAY  => sub { $_[0] },
                 HASH   => sub { _merge($_[0], $_[1], $_[2]) },
        }
    };
    for my $key (keys %{$_[0]}) {
        my ($left_ref, $right_ref)
            = map { ref($_->{$key}) =~ m[^(HASH|ARRAY)$]o ? $1 : 'SCALAR' }
            ($_[0], $_[1]);

        #warn sprintf '%-12s [%6s|%-6s]', $key, $left_ref, $right_ref;
        $return->{$key} = $merge_precedent->{$left_ref}{$right_ref}
            ->($_[0]->{$key}, $_[1]->{$key});
    }
    return $return;
}

sub get {
    my ($s, $var) = @_;
    return    if !defined $var;
    return $2 if $var =~ m[^(["'])(.+)\1$]o;
    my @path = split $Template::Liquid::Utility::VariableAttributeSeparator,
        $var;
    my $cursor = \$s->{scopes}[-1];
    return $var
        if $var =~ m[^[-\+]?(\d*\.)?\d+$]o && !exists $$cursor->{$path[0]};
    return     if $var eq '';
    return ''  if $var eq '""';
    return ""  if $var eq "''";
    return     if $var eq 'null';
    return     if $var eq 'nil';
    return     if $var eq 'blank';
    return     if $var eq 'empty';
    return !1  if $var eq 'false';
    return !!1 if $var eq 'true';

    if ($var =~ m[^\(\s*(\S+?)\s*\.\.\s*(\S+?)\s*\)$]o) {
        my ($first, $last) = (scalar $s->get($1), scalar $s->get($2));

        # Ends are integers, as in Ruby Liquid, except two words, which count
        # as Perl's .. counts them: ("a".."e").
        ($first, $last) = (_integer($first), _integer($last))
            if grep { !defined || ref || !m[\A[a-zA-Z]+[0-9]*\z] } $first,
            $last;
        return $s->_range($var, $first, $last);
    }

    # A name, then any number of .key and [expression], as Ruby Liquid's
    # VariableLookup scans them: the dots and spaces between are not read.
    my (@keys, $named);
    for my $step (_lookup_steps($var)) {
        my ($kind, $text) = @$step;
        $named //= $kind eq 'name';
        $text =~ s[^\s+|\s+$][]g if $kind ne 'name';
        my $key = $kind eq 'name' ? $text : scalar $s->get($text);

        # A bare word naming no variable, or one holding no usable key, is the
        # key itself: hash[key]. Ruby Liquid finds nothing there.
        $key = $text
            if (!defined $key || ref $key)
            && $kind ne 'name'
            && $text =~ m[\A[\w\-]+\??\z];
        CORE::push @keys, $key;
    }
    return if !@keys;
    shift @keys
        if $named && $keys[0] eq 'self' && !exists $$cursor->{self};
STEP: while (@keys) {
        my $crumb = shift @keys;
        return if !defined $crumb;
        my $reftype = ref $$cursor;
        if (Scalar::Util::blessed($$cursor) && $$cursor->can($crumb)) {
            my $can = $$cursor->can($crumb);
            my $val = $can->($$cursor);
            return $val if !@keys;
            $cursor = \$val;
            next STEP;
        }
        elsif ($reftype eq 'HASH') {
            if (exists $$cursor->{$crumb}) {
                return $$cursor->{$crumb} if !@keys;
                $cursor = \$$cursor->{$crumb};
                next STEP;
            }

            # A key of that name comes first, as in Ruby Liquid.
            return scalar keys %{$$cursor} if $crumb eq 'size' && !@keys;
            return ();
        }
        elsif ($reftype eq 'ARRAY') {
            return scalar @{$$cursor} if $crumb eq 'size' && !@keys;
            $crumb = 0          if $crumb eq 'first';
            $crumb = $#$$cursor if $crumb eq 'last';
            return () if $crumb !~ m[\A-?\d+\z];
            return () if $crumb >= @$$cursor || -$crumb > @$$cursor;
            return $$cursor->[$crumb] if !@keys;
            $cursor = \$$cursor->[$crumb];
            next STEP;
        }
        return length $$cursor
            if $crumb eq 'size' && !@keys && defined $$cursor && !$reftype;
        return ();
    }
    return $$cursor;
}

# The steps of a variable lookup, as [name => 'key'] or [expression => '...'],
# for the text between a pair of brackets (pairs nest). One pass pairs the
# brackets, so an unpaired [ is skipped, as Ruby Liquid's scan skips it,
# without searching the rest of the text again.
sub _lookup_steps {
    my $var = shift;
    my (%close, @open);
    for my $i (0 .. length($var) - 1) {
        my $c = substr $var, $i, 1;
        if    ($c eq '[')          { CORE::push @open, $i }
        elsif ($c eq ']' && @open) { $close{CORE::pop @open} = $i }
    }
    my @steps;
    pos($var) = 0;
    while (pos($var) < length $var) {
        my $at = pos $var;
        if (defined(my $end = $close{$at})) {
            CORE::push @steps,
                [expression => substr $var, $at + 1, $end - $at - 1];
            pos($var) = $end + 1;
        }
        elsif ($var =~ m[\G([\w\-]+\??)]gc) {
            CORE::push @steps, [name => $1];
        }
        else { pos($var) = $at + 1 }
    }
    return @steps;
}

# A range's end as Ruby Liquid reads it: a number truncated to an integer, a
# string as its leading integer, anything else as 0.
sub _integer {
    my $x = shift;
    return 0      if !defined $x || ref $x;
    return int $x if Scalar::Util::looks_like_number($x);
    return $x =~ m[\A\s*([-+]?\d+)] ? $1 + 0 : 0;
}

sub set {
    my ($s, $var, $val) = @_;
    my $var_reftype = ref $val;
    my @path = split $Template::Liquid::Utility::VariableAttributeSeparator,
        $var;
    my $cursor = \$s->{scopes}[-1];
    $cursor = \$$cursor->{shift @path} if (exists $$cursor->{$path[0]});
STEP: while (@path) {
        my $crumb   = shift @path;
        my $reftype = ref $$cursor;
        if ($reftype eq 'HASH') {
            if (!@path) {
                if (exists $$cursor->{$crumb}) {

                    # TODO: If the reftype is different, mention it
                }
                return $$cursor->{$crumb} = $val;
            }
            else {
                $$cursor->{$crumb} = $path[0] =~ m[\D] ? {} : []
                    if !exists $$cursor->{$crumb};
                $cursor = \$$cursor->{$crumb};
                next STEP;
            }
        }
        elsif ($reftype eq 'ARRAY') {
            if ($crumb =~ m[\D]) {

                # TODO: Let the user know
            }
            if (!@path) {
                if (exists $$cursor->[$crumb]) {

                    # TODO: If the reftype is different, mention it
                }
                return $$cursor->[$crumb] = $val;
            }
            else {
                $$cursor->[$crumb] = $path[0] =~ m[\D] ? {} : []
                    if !exists $$cursor->[$crumb];
                $cursor = \$$cursor->[$crumb];
                next STEP;
            }
        }
        else {
            if (!@path) {
                if ($crumb =~ m[\D]) {
                    $$cursor = {};
                    return $$cursor->{$crumb} = $val;
                }
                $$cursor = [];
                return $$cursor->[$crumb] = $val;
            }
            else {
                $$cursor->{$crumb} = $path[0] =~ m[\D] ? {} : []
                    if !exists $$cursor->[$crumb];
                $cursor = \$$cursor->{$crumb};
                next STEP;
            }
        }
    }
    return $$cursor = $val;
}
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Context - Complex Variable Keeper

=head1 Description

This is really only to be used internally.

=head1 Author

Sanko Robinson <sanko@cpan.org> - http://sankorobinson.com/

CPAN ID: SANKO

=head1 License and Legal

Copyright (C) 2009-2022 by Sanko Robinson E<lt>sanko@cpan.orgE<gt>

This program is free software; you can redistribute it and/or modify it under
the terms of L<The Artistic License
2.0|http://www.perlfoundation.org/artistic_license_2_0>. See the F<LICENSE>
file included with this distribution or L<notes on the Artistic License
2.0|http://www.perlfoundation.org/artistic_2_0_notes> for clarification.

When separated from the distribution, all original POD documentation is covered
by the L<Creative Commons Attribution-Share Alike 3.0
License|http://creativecommons.org/licenses/by-sa/3.0/us/legalcode>. See the
L<clarification of the
CCA-SA3.0|http://creativecommons.org/licenses/by-sa/3.0/us/>.

=cut
