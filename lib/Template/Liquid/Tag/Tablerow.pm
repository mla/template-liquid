package Template::Liquid::Tag::Tablerow;
our $VERSION = '1.0.23';
use strict;
use warnings;
require Template::Liquid::Error;
require Template::Liquid::Utility;
require Template::Liquid::Context;
use base 'Template::Liquid::Tag';
sub import { Template::Liquid::register_tag('tablerow') }

sub new {
    my ($class, $args) = @_;
    raise Template::Liquid::Error {type     => 'Context',
                                   template => $args->{template},
                                   message  => 'Missing template argument',
                                   fatal    => 1
        }
        if !defined $args->{'template'};
    raise Template::Liquid::Error {type     => 'Context',
                                   template => $args->{template},
                                   message  => 'Missing parent argument',
                                   fatal    => 1
        }
        if !defined $args->{'parent'};
    my $attrs = defined $args->{'attrs'} ? $args->{'attrs'} : '';
    if ($attrs !~ m[^\s*(\w+)\s+in\s+(\([^()]*\)|[^\s,]+)\s*,?\s*(.*?)\s*$]so)
    {   raise Template::Liquid::Error {
                       template => $args->{template},
                       type     => 'Syntax',
                       message => 'Bad argument list in ' . $args->{'markup'},
                       fatal   => 1
        };
    }
    my ($var, $collection, $rest) = ($1, $2, $3);
    my %attributes = $rest
        =~ m[(\w[\w\-]*)\s*:\s*($Template::Liquid::Utility::QuotedFragment)]g;
    return
        bless {name            => $var . '-' . $collection,
               nodelist        => [],
               attributes      => \%attributes,
               collection_name => $collection,
               variable_name   => $var,
               tag_name        => $args->{'tag_name'},
               end_tag         => 'end' . $args->{'tag_name'},
               template        => $args->{'template'},
               parent          => $args->{'parent'},
               markup          => $args->{'markup'}
        }, $class;
}

# The body in a table cell for each item, cols cells to a row, as Ruby Liquid
# renders it, with tablerowloop for the cell's place in the table.
sub render {
    my ($s)     = @_;
    my $context = $s->{template}{context};
    my $attr    = $s->{attributes};
    my $list    = $context->get($s->{collection_name});
    return '' if !defined $list;
    my @items
        = ref $list eq 'ARRAY' ? @$list
        : ref $list eq 'HASH'  ? map { [$_, $list->{$_}] } sort keys %$list
        : $list eq ''          ? ()
        :                        ($list);
    my $integer = sub {
        exists $attr->{$_[0]}
            ? Template::Liquid::Context::_integer(
                                         scalar $context->get($attr->{$_[0]}))
            : $_[1];
    };
    my $from = $integer->('offset', 0);
    my $to = exists $attr->{limit} ? $from + $integer->('limit', 0) : @items;
    @items
        = $to > $from && $from < @items
        ? @items[$from .. ($to > @items ? @items : $to) - 1]
        : ();
    my $length = @items;
    my $cols   = $integer->('cols', $length);
    my $out    = qq[<tr class="row1">\n];
    $context->stack(
        sub {
            my ($row, $col) = (1, 1);
            for my $index (0 .. $#items) {
                $context->set($s->{variable_name}, $items[$index]);
                $context->set('tablerowloop',
                              {length    => $length,
                               row       => $row,
                               col       => $col,
                               col0      => $col - 1,
                               index     => $index + 1,
                               index0    => $index,
                               rindex    => $length - $index,
                               rindex0   => $length - $index - 1,
                               first     => !!($index == 0),
                               last      => !!($index == $length - 1),
                               col_first => !!($col == 1),
                               col_last  => !!($col == $cols)
                              }
                );
                $out .= qq[<td class="col$col">]
                    . $s->SUPER::render() . '</td>';
                $s->{template}{continue} = 0;
                if ($s->{template}{break}) {
                    $s->{template}{break} = 0;
                    last;
                }
                $out .= qq[</tr>\n<tr class="row] . ($row + 1) . '">'
                    if $col == $cols && $index != $#items;
                if ($col == $cols) { ($col, $row) = (1, $row + 1) }
                else               { $col++ }
            }
        }
    );
    return $out . "</tr>\n";
}
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Tag::Tablerow - An HTML table from a list

=head1 Synopsis

    <table>
    {% tablerow product in products cols:2 limit:4 %}
      {{ product.title }}
    {% endtablerow %}
    </table>

=head1 Description

C<tablerow> renders its body once for each item, each in a C<< <td> >>,
C<cols> to a C<< <tr> >>, as in Ruby Liquid. C<limit> and C<offset> work as in
L<for|Template::Liquid::Tag::For>, and C<break> and C<continue> too. Inside,
C<tablerowloop> has C<length>, C<row>, C<col>, C<col0>, C<index>, C<index0>,
C<rindex>, C<rindex0>, C<first>, C<last>, C<col_first> and C<col_last>.

=head1 Author

Sanko Robinson <sanko@cpan.org> - http://sankorobinson.com/

The original Liquid template system was developed by jadedPixel
(http://jadedpixel.com/) and Tobias Lütke (http://blog.leetsoft.com/).

=head1 License and Legal

Copyright (C) 2012-2022 by Sanko Robinson E<lt>sanko@cpan.orgE<gt>

This program is free software; you can redistribute it and/or modify it under
the terms of The Artistic License 2.0.  See the F<LICENSE> file included with
this distribution or http://www.perlfoundation.org/artistic_license_2_0.  For
clarification, see http://www.perlfoundation.org/artistic_2_0_notes.

When separated from the distribution, all original POD documentation is covered
by the Creative Commons Attribution-Share Alike 3.0 License.  See
http://creativecommons.org/licenses/by-sa/3.0/us/legalcode.  For clarification,
see http://creativecommons.org/licenses/by-sa/3.0/us/.

=cut
