//
//  CGLayoutContext+CGFont+cairo.m
//  MulleCGCairo
//
//  Copyright (c) 2026 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#import "import-private.h"

#import <MulleCG/CGLayoutContext+CGFont.h>
#import <MulleCG/CGContext+Drawing.h>
#import <MulleCG/CGSystemFont.h>

#include <assert.h>


//
// Bundled faces, the same names and the same data as MulleCGNanovg uses.
// A script that selects "sans", "sans-bold", "sans-italic", "mono",
// "symbols", "symbols2", "icons" or "emoji" therefore renders on Cairo
// without a font file on disk. That matters most for the last two: entypo and
// Noto Emoji are not system font families, so fontconfig can not resolve them.
//
// The arrays are string literals, so the size of the face is sizeof() - 1 and
// the data stays read-only for the life of the process.
//
static unsigned char   NotoSans_ttf[] =
#include "_NotoSans-VariableFont_wdth,wght.ttf.inc"
;
#define s_NotoSans_ttf   (sizeof( NotoSans_ttf) - 1)

static unsigned char   NotoSans_Italic_ttf[] =
#include "_NotoSans-Italic-VariableFont_wdth,wght.ttf.inc"
;
#define s_NotoSans_Italic_ttf   (sizeof( NotoSans_Italic_ttf) - 1)

static unsigned char   Noto_Symbols_ttf[] =
#include "_NotoSansSymbols-VariableFont_wght.ttf.inc"
;
#define s_Noto_Symbols_ttf   (sizeof( Noto_Symbols_ttf) - 1)

static unsigned char   Noto_Symbols2_ttf[] =
#include "_NotoSansSymbols2-Regular.ttf.inc"
;
#define s_Noto_Symbols2_ttf   (sizeof( Noto_Symbols2_ttf) - 1)

static unsigned char   Noto_Emoji_ttf[] =
#include "_NotoEmoji-VariableFont_wght.ttf.inc"
;
#define s_Noto_Emoji_ttf   (sizeof( Noto_Emoji_ttf) - 1)

static unsigned char   entypo_ttf[] =
#include "_entypo.ttf.inc"
;
#define s_entypo_ttf   (sizeof( entypo_ttf) - 1)

static unsigned char   NotoSansMono_Regular_ttf[] =
#include "_NotoSansMono-Regular.ttf.inc"
;
#define s_NotoSansMono_Regular_ttf   (sizeof( NotoSansMono_Regular_ttf) - 1)

//
// "sans-bold" gets the real Bold face. The NanoVG backend aliases it to the
// variable Noto Sans, which fontstash can not instantiate at another weight,
// so there it draws at regular weight.
//
static unsigned char   NotoSans_Bold_ttf[] =
#include "_NotoSans-Bold.ttf.inc"
;
#define s_NotoSans_Bold_ttf   (sizeof( NotoSans_Bold_ttf) - 1)


static struct
{
   char                *name;
   struct mulle_data   data;
}
font_by_name[] =
{
   { .name = "sans",        { .bytes = NotoSans_ttf,        .length = s_NotoSans_ttf }},
   { .name = "sans-bold",   { .bytes = NotoSans_Bold_ttf,   .length = s_NotoSans_Bold_ttf }},
   { .name = "sans-italic", { .bytes = NotoSans_Italic_ttf, .length = s_NotoSans_Italic_ttf }},
   { .name = "mono",        { .bytes = NotoSansMono_Regular_ttf, .length = s_NotoSansMono_Regular_ttf }},
   { .name = "symbols",     { .bytes = Noto_Symbols_ttf,    .length = s_Noto_Symbols_ttf }},
   { .name = "symbols2",    { .bytes = Noto_Symbols2_ttf,   .length = s_Noto_Symbols2_ttf }},
   { .name = "icons",       { .bytes = entypo_ttf,          .length = s_entypo_ttf }},
   { .name = "emoji",       { .bytes = Noto_Emoji_ttf,      .length = s_Noto_Emoji_ttf }}
};


@implementation CGLayoutContext ( CGFont_cairo)

@dependency CGLayoutContext( CGFont);


//
// The data belongs to the library and outlives every context, so the font
// function table copies it into storage the font owns (freeData is NO).
//
- (CGFont *) bundledFontWithNameUTF8String:(char *) name
{
   struct mulle_data   data;
   NSUInteger          i;
   NSUInteger          n;

   n = sizeof( font_by_name) / sizeof( font_by_name[ 0]);
   for( i = 0; i < n; i++)
      if( ! strcmp( font_by_name[ i].name, name))
      {
         data = font_by_name[ i].data;
         return( [self fontWithCData:data
                             fontNameUTF8String:name
                                      faceIndex:0]);
      }
   return( nil);
}


//
// Names the table does not know are looked up in the system fonts: first as a
// real file (through fontconfig), so the face has a known path and collection
// index, and then through Cairo's toy font API, which resolves the family name
// on its own.
//
- (CGFont *) systemFontWithNameUTF8String:(char *) name
{
   struct CGSystemFontDescriptor   descriptor = { 0 };
   struct CGSystemFontQuery        query;
   CGFont                          *font;
   CGFontID                        fontID;
   BOOL                            resolved;

   query.familyUTF8String = name;
   query.weight           = 0;
   query.italic           = NO;

   resolved = CGSystemFontIsAvailable() &&
              CGSystemFontResolve( &query, &descriptor);
   if( resolved)
   {
      font = [self fontWithContentsOfFileWithFileRepresentationString:descriptor.pathUTF8String
                                                   fontNameUTF8String:name
                                                            faceIndex:descriptor.faceIndex];
      CGSystemFontDescriptorDone( &descriptor);
      if( font)
         return( font);
   }

   fontID = CGContextCreateFont( self, name, NULL);
   if( fontID == CGFontIDInvalid)
      return( nil);

   font = [CGFont fontWithNameUTF8String:name
                                  fontID:fontID];
   if( ! font)
      return( nil);

   mulle_map_insert( &_fontMap, name, font);
   return( font);
}


//
// Text the selected face has no glyphs for is drawn with the emoji face, which
// carries the pictographs a text face lacks. This is only useful because the
// text functions switch faces inside a string; with one face for a whole run
// it would turn the letters into tofu.
//
- (void) attachEmojiFallbackToFont:(CGFont *) font
{
   CGFont    *emoji;
   CGFontID  baseFontID;

   baseFontID = [font fontID];
   emoji      = [self fontWithNameUTF8String:"emoji"];
   if( ! emoji || [emoji fontID] == baseFontID)
      return;

   CGContextAddFallbackFontId( self, baseFontID, [emoji fontID]);
}


- (CGFont *) fontWithNameUTF8String:(char *) name
{
   CGFont   *font;

   if( ! name)
   {
      name = _defaultFontName;
      if( ! name)
         return( nil);
   }

   font = mulle_map_get( &_fontMap, name);
   if( font)
      return( font);

   font = [self bundledFontWithNameUTF8String:name];
   if( ! font)
      font = [self systemFontWithNameUTF8String:name];
   if( ! font)
      return( nil);

   if( strcmp( name, "emoji"))
      [self attachEmojiFallbackToFont:font];
   return( font);
}


- (CGFont *) fallbackFont
{
   CGFont   *font;

   font = mulle_map_get( &_fontMap, "fallback");
   if( font)
      return( font);

   font = [self fontWithNameUTF8String:"emoji"];
   if( ! font)
      font = [self fontWithNameUTF8String:"sans"];
   if( font)
      mulle_map_insert( &_fontMap, "fallback", font);
   return( font);
}


- (void *) internalFontHandleOfFont:(CGFont *) font
{
   if( ! font)
      return( NULL);
   return( CGContextGetFontHandle( self, (int) [font fontID]));
}


- (void *) internalFontHandle
{
   return( CGContextGetFontHandle( self, -1));
}

@end
