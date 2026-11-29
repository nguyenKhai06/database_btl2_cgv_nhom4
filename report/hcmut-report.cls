\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{hcmut-report}

\DeclareOption*{\PassOptionsToClass{\CurrentOption}{article}}
\ProcessOptions\relax
\LoadClass[11pt,a4paper]{article}

\RequirePackage[utf8]{vntex,inputenc}
\RequirePackage{anyfontsize,amsmath,amssymb}
\RequirePackage[T5]{fontenc}

\RequirePackage{geometry,graphicx,indentfirst,setspace}
\RequirePackage{booktabs}
\RequirePackage[center]{caption}

\RequirePackage{fancyhdr,hyperref}
\RequirePackage[super,square,sort]{natbib}

% Change to '[english,vietnamese]' to use Vietnamese labels
\RequirePackage[vietnamese]{babel}

% Custom commands
\newcommand{\Month}{
  \ifcase \the\month
  \or THÁNG 1
  \or THÁNG 2
  \or THÁNG 3
  \or THÁNG 4
  \or THÁNG 5
  \or THÁNG 6
  \or THÁNG 7
  \or THÁNG 8
  \or THÁNG 9
  \or THÁNG 10
  \or THÁNG 11
  \or THÁNG 12
  \fi
}

\newcommand{\@upperuniname}{Đại học Quốc Gia Thành phố Hồ Chí Minh}
\newcommand{\@uniname}{Trường Đại học Bách Khoa}

\newcommand{\@deptname}{Khoa Khoa học và Kỹ thuật Máy Tính}
\newcommand{\deptname}[1]{\renewcommand{\@deptname}{#1}}

\newcommand{\@coursename}{Course name}
\newcommand{\coursename}[1]{\renewcommand{\@coursename}{#1}}

\newcommand{\@reporttype}{Assignment Report}
\newcommand{\reporttype}[1]{\renewcommand{\@reporttype}{#1}}

\renewcommand{\@title}{Report title}

\newcommand{\@instructor}{Instructor}
\newcommand{\instructor}[1]{\renewcommand{\@instructor}{#1}}

\newcommand{\@class}{Class:\ H (xxxxxxx)}
\newcommand{\class}[1]{\renewcommand{\@class}{#1}}

\newcommand{\@stuname}{STUDENT:\ H (xxxxxxx)}
\newcommand{\stuname}[1]{\renewcommand{\@stuname}{#1}}

\newcommand{\@reportplace}{Thành phố Hồ Chí Minh}
\newcommand{\reportplace}[1]{\renewcommand{\@reportplace}{#1}}

\newcommand{\@reporttime}{\Month \the\year}
\newcommand{\reporttime}[1]{\renewcommand{\@reporttime}{#1}}

% Configurations
%\graphicspath{{subdir1/}{subdir2/}{subdir3/}...{subdirn/}}

\geometry{
  paper=a4paper,
  inner=3cm,
  outer=2cm,
  vmargin=2cm,
  includeheadfoot=true,
  headheight=35pt
}

\onehalfspacing
\raggedbottom
\renewcommand{\arraystretch}{1.2}

% Set depth of numbering for sections and table of contents
\setcounter{secnumdepth}{3}
\setcounter{tocdepth}{3}

% Set depth of numbering for counters
\AtBeginDocument{\counterwithin{equation}{section}}
\AtBeginDocument{\counterwithin{table}{section}}
\AtBeginDocument{\counterwithin{figure}{section}}

\AtBeginDocument{\renewcommand*\bibname{References}}

\hypersetup{
  colorlinks=true,
  linkcolor=black,
  citecolor=red,
  urlcolor=blue
}

% \renewcommand{\headrulewidth}{0.3pt}
% \renewcommand{\footrulewidth}{0pt}

% \pagestyle{fancy}
% \fancyhf{}

%\renewcommand{\subsectionmark}[1]{\markright{\thesubsection.\ #1}}

\let\@footername\@empty
\newcommand{\setfootername}[1]{%
  \gdef\@footername{#1}%
  \markright{#1}%
}
\newcommand{\clearfootername}{\global\let\@footername\@empty}
\newcommand{\@currentfootername}{%
  \ifx\@footername\@empty
    \rightmark
  \else
    \@footername
  \fi
}

\renewcommand{\sectionmark}[1]{%
  \clearfootername
  \markboth{#1}{#1}%
}
\renewcommand{\subsectionmark}[1]{%
  \clearfootername
  \markright{#1}%
}

% The drawing units are interpreted as multiples of \unitlength
% unless a unit is given
%\setlength{\unitlength}{1pt}

% \if@twoside
%   \fancyhead[EL]{
%     \bfseries
%     \begin{tabular}{rl}
%       \begin{picture}(25pt,15pt)
%         \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
%       \end{picture}
%       \begin{tabular}{l}
%         \ttfamily\@uniname \\
%         \ttfamily\@deptname \\
%       \end{tabular}
%     \end{tabular}
%   }
%   \fancyhead[OR]{
%     \bfseries
%     \begin{tabular}{rl}
%       \begin{tabular}{r}
%         \ttfamily\@uniname \\
%         \ttfamily\@deptname \\
%       \end{tabular}
%       \begin{picture}(25pt,15pt)
%         \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
%       \end{picture}
%     \end{tabular}
%   }
% \else
%   \fancyhead[R]{
%     \bfseries
%     \begin{tabular}{rl}
%       \begin{tabular}{r}
%         \ttfamily\@uniname \\
%         \ttfamily\@deptname \\
%       \end{tabular}
%       \begin{picture}(25pt,15pt)
%         \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
%       \end{picture}
%     \end{tabular}
%   }
% \fi

\renewcommand{\headrulewidth}{0.3pt}

% 1. Đổi thành 0.4pt để hiện đường kẻ ngang ở chân trang
\renewcommand{\footrulewidth}{0.4pt}

\pagestyle{fancy}
% 2. Lệnh này xóa toàn bộ số trang mặc định (kể cả số ở giữa)
\fancyhf{}

% 3. Phần Header của bạn
\if@twoside
  \fancyhead[EL]{
    \bfseries
    \begin{tabular}{rl}
      \begin{picture}(25pt,15pt)
        \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
      \end{picture}
      \begin{tabular}{l}
        \ttfamily\@uniname \\
        \ttfamily\@deptname \\
      \end{tabular}
    \end{tabular}
  }
  \fancyhead[OR]{
    \bfseries
    \begin{tabular}{rl}
      \begin{tabular}{r}
        \ttfamily\@uniname \\
        \ttfamily\@deptname \\
      \end{tabular}
      \begin{picture}(25pt,15pt)
        \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
      \end{picture}
    \end{tabular}
  }
  
  % --- Footer cho chế độ in 2 mặt ---
  \fancyfoot[EL]{\textbf{\thepage}}
  \fancyfoot[ER]{\parbox[t]{0.8\textwidth}{\raggedleft \footnotesize\nouppercase{\leftmark}}}
  
  \fancyfoot[OL]{\parbox[t]{0.8\textwidth}{\raggedright \footnotesize\nouppercase{\leftmark}}}
  \fancyfoot[OR]{\textbf{\thepage}}

\else
  \fancyhead[L]{
    \bfseries
    \begin{tabular}{rl}
      \begin{picture}(25pt,15pt)
        \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
      \end{picture}
      \begin{tabular}{l}
        \ttfamily\@uniname \\
        \ttfamily\@deptname \\
      \end{tabular}
    \end{tabular}
  }
  
  % --- Footer cho chế độ in 1 mặt ---
  \fancyfoot[L]{\parbox[t]{0.8\textwidth}{\raggedright \footnotesize\nouppercase{\leftmark}}}
  \fancyfoot[R]{\textbf{\thepage}}
\fi

% 4. Đồng bộ luôn cho các trang bắt đầu chương/mục lục (trang dùng kiểu plain)
\fancypagestyle{plain}{
  \fancyhf{} % Xóa số 1 ở giữa của trang plain
  \renewcommand{\footrulewidth}{0.4pt}
  \fancyfoot[L]{\parbox[t]{0.7\textwidth}{\raggedright \footnotesize\nouppercase{\leftmark}}}
  \fancyfoot[R]{\textbf{\thepage}}
}

\fancypagestyle{tocstyle}{
  \fancyhf{}
  \if@twoside
    \fancyhead[EL]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
    \fancyhead[OR]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{tabular}{r}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
      \end{tabular}
    }
  \else
    \fancyhead[L]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
  \fi
  \renewcommand{\headrulewidth}{0.3pt}
  \renewcommand{\footrulewidth}{0.3pt}
  \fancyfoot[C]{\thepage}
}

\fancypagestyle{tocstyleswapped} {
  \fancyhf{}
  \if@twoside
    \fancyhead[OL]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
    \fancyhead[ER]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{tabular}{r}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
      \end{tabular}
    }
  \else
    \fancyhead[L]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
  \fi
  \renewcommand{\headrulewidth}{0.3pt}
  \renewcommand{\footrulewidth}{0.3pt}
  \fancyfoot[C]{\thepage}
}

\fancypagestyle{fancyswapped}{
  \fancyhf{}
  \if@twoside
    \fancyhead[OL]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
    \fancyhead[ER]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{tabular}{r}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
      \end{tabular}
    }
    \fancyfoot[OL]{\textbf{\thepage}}
    \fancyfoot[OR]{\parbox[t]{0.8\textwidth}{\raggedleft \footnotesize\nouppercase{\@currentfootername}}}
    \fancyfoot[EL]{\parbox[t]{0.8\textwidth}{\raggedright \footnotesize\nouppercase{\@currentfootername}}}
    \fancyfoot[ER]{\textbf{\thepage}}
  \else
    \fancyhead[L]{%
      \bfseries
      \begin{tabular}{rl}
        \begin{picture}(25pt,15pt)
          \put(0,-8pt){\includegraphics[width=20pt]{graphics/hcmut.png}}
        \end{picture}
        \begin{tabular}{l}
          \ttfamily\@uniname \\
          \ttfamily\@deptname \\
        \end{tabular}
      \end{tabular}
    }
    \fancyfoot[L]{\textbf{\thepage}}
    \fancyfoot[R]{\parbox[t]{0.8\textwidth}{\raggedleft \footnotesize\nouppercase{\@currentfootername}}}
  \fi
  \renewcommand{\headrulewidth}{0.3pt}
  \renewcommand{\footrulewidth}{0.4pt}
}

% \fancyfoot[C]{\thepage}

% Custom pages and sections
\newcommand{\coverpage}{
  \pagestyle{empty}

  \vspace*{-3\baselineskip}
  \begin{center}
    \MakeUppercase{\@upperuniname}

    \MakeUppercase{\@uniname}

    \MakeUppercase{\@deptname}
    \vfill
    \includegraphics[scale=0.45]{graphics/hcmut.png}
    \vfill
    \bfseries
    {\centering
    \LARGE\bfseries \@coursename\par}
    \vspace{0.35\baselineskip}
    {\centering\rule{0.8\linewidth}{0.6pt}\par}
    \vspace{0.65\baselineskip}
    {\centering\LARGE\bfseries \@reporttype\par}
    \vspace{0.75\baselineskip}
    {\centering\Large\parbox{0.9\linewidth}{\centering\setstretch{1.2}\@title}\par}
    \vspace{0.45\baselineskip}
    {\centering\rule{0.8\linewidth}{0.6pt}\par}
    \vfill
    \mdseries
    {\large
    \renewcommand{\arraystretch}{1.2}
    \begin{tabular}{rl}
      \textbf{Giảng viên hướng dẫn:} & \@instructor \\
      \textbf{Nhóm:} & \@class \\
    \end{tabular}}

    \vspace{0.9\baselineskip}

    {\small
    \renewcommand{\arraystretch}{1.3}
    \setlength{\tabcolsep}{6pt}
    \resizebox{0.87\textwidth}{!}{%
    \begin{tabular}{|c|l|c|c|c|}
    \hline
    \textbf{STT} & \multicolumn{1}{c|}{\textbf{Họ và tên}} & \textbf{MSSV} & \textbf{Lớp} & \textbf{Hoàn thành}\\
    \hline
    \@stuname
    \hline
    \end{tabular}%
    }}
    \vfill
    \MakeUppercase{\@reportplace, \@reporttime}
  \end{center}

  \clearpage
  \pagestyle{fancy}
}
